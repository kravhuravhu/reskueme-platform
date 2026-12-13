import { Router } from "express";
import { z } from "zod";
import Redis from "ioredis";
import { WebSocketServer } from "ws";
import { pool } from "../db/pool";
import { checkIncidentEntitlement } from "../services/entitlement";
import { findCoveringPartner } from "../services/geoMatcher";
import {
  broadcastWsEvent,
  clearEscalationTimer,
  scheduleEscalationTimer,
} from "../services/escalationWorker";

const createIncidentSchema = z.object({
  userId: z.string().uuid(),
  incidentType: z.enum(["LIVE_SOS", "TEST_SOS"]).default("LIVE_SOS"),
  triggerChannel: z.enum(["APP_DATA", "SMS_FALLBACK"]).default("APP_DATA"),
  callMode: z.enum(["DIRECT_PHONE", "IN_APP_VOIP"]).optional(),
  lat: z.number().min(-90).max(90),
  lng: z.number().min(-180).max(180),
  accuracyMeters: z.number().nonnegative().optional(),
  speedMps: z.number().nonnegative().optional(),
  headingDegrees: z.number().min(0).max(360).optional(),
  batteryPercent: z.number().int().min(0).max(100).optional(),
  capturedAt: z.string().datetime().optional(),
});

const confirmDispatchSchema = z.object({
  operatorId: z.string().uuid().optional(),
  notes: z.string().max(1000).optional(),
});

const falseAlarmSchema = z.object({
  actorId: z.string().uuid().optional(),
  actorRole: z.enum(["USER", "OPERATOR", "ADMIN"]).default("USER"),
  nationalIdLast4: z.string().length(4).optional(),
  notes: z.string().max(1000).optional(),
});

export function createIncidentsRouter(redis: Redis, wss: WebSocketServer): Router {
  const router = Router();

  // Create Live SOS or Monthly Test SOS
  router.post("/", async (req, res) => {
    const parsed = createIncidentSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        error: "VALIDATION_ERROR",
        details: parsed.error.flatten(),
      });
    }

    const input = parsed.data;

    try {
      const matchedPartner = await findCoveringPartner(input.lat, input.lng);

      const entitlement = await checkIncidentEntitlement({
        userId: input.userId,
        incidentType: input.incidentType,
        callMode: input.callMode,
        hasPartnerCoverage: Boolean(matchedPartner),
      });

      if (!entitlement.allowed || !entitlement.user) {
        return res.status(403).json({
          error: entitlement.code ?? "FORBIDDEN",
          message: entitlement.reason ?? "Incident not permitted",
        });
      }

      const client = await pool.connect();
      try {
        await client.query("BEGIN");

        const tenantRes = await client.query<{ call_timeout_seconds: number }>(
          `SELECT call_timeout_seconds FROM tenants WHERE id = $1`,
          [entitlement.user.tenantId]
        );
        const callTimeoutSeconds = tenantRes.rows[0]?.call_timeout_seconds ?? 25;

        const effectiveCallMode =
          input.callMode ??
          (entitlement.user.userType === "B2C_INDIVIDUAL" && input.incidentType === "TEST_SOS"
            ? "IN_APP_VOIP"
            : "DIRECT_PHONE");

        const incidentInsert = await client.query<{
          id: string;
          status: string;
          triggered_at: string;
        }>(
          `
          INSERT INTO incidents (
            tenant_id, user_id, incident_type, trigger_channel, status, call_mode
          )
          VALUES ($1, $2, $3, $4, 'PENDING_VERIFICATION', $5)
          RETURNING id, status, triggered_at
          `,
          [
            entitlement.user.tenantId,
            entitlement.user.id,
            input.incidentType,
            input.triggerChannel,
            effectiveCallMode,
          ]
        );

        const incident = incidentInsert.rows[0];
        const capturedAtIso = input.capturedAt ?? new Date().toISOString();

        await client.query(
          `
          INSERT INTO incident_locations (
            incident_id, sequence_num, coords, accuracy_meters,
            speed_mps, heading_degrees, battery_percent, captured_at
          )
          VALUES (
            $1, 1, ST_SetSRID(ST_MakePoint($2, $3), 4326)::geography,
            $4, $5, $6, $7, $8::timestamptz
          )
          `,
          [
            incident.id,
            input.lng,
            input.lat,
            input.accuracyMeters ?? null,
            input.speedMps ?? null,
            input.headingDegrees ?? null,
            input.batteryPercent ?? null,
            capturedAtIso,
          ]
        );

        if (input.incidentType === "TEST_SOS") {
          await client.query(`UPDATE users SET last_test_sos_at = NOW() WHERE id = $1`, [
            entitlement.user.id,
          ]);
        }

        await client.query(
          `
          INSERT INTO audit_logs (
            tenant_id, actor_id, actor_role, action, entity_type, entity_id, metadata
          )
          VALUES ($1, $2, 'USER', 'INCIDENT_TRIGGERED', 'incident', $3, $4::jsonb)
          `,
          [
            entitlement.user.tenantId,
            entitlement.user.id,
            incident.id,
            JSON.stringify({
              incidentType: input.incidentType,
              triggerChannel: input.triggerChannel,
              callMode: effectiveCallMode,
              matchedPartnerId: matchedPartner?.partnerId ?? null,
            }),
          ]
        );

        await client.query("COMMIT");

        await scheduleEscalationTimer(redis, incident.id, callTimeoutSeconds);

        const payload = {
          incidentId: incident.id,
          tenantId: entitlement.user.tenantId,
          userId: entitlement.user.id,
          incidentType: input.incidentType,
          status: incident.status,
          callMode: effectiveCallMode,
          callTimeoutSeconds,
          matchedPartner,
          latestLocation: {
            lat: input.lat,
            lng: input.lng,
            accuracyMeters: input.accuracyMeters ?? null,
            capturedAt: capturedAtIso,
          },
          triggeredAt: incident.triggered_at,
        };

        broadcastWsEvent(wss, {
          event: "incident.created",
          ...payload,
        });

        return res.status(201).json(payload);
      } catch (txErr) {
        await client.query("ROLLBACK");
        throw txErr;
      } finally {
        client.release();
      }
    } catch (err) {
      console.error("Failed to create incident:", err);
      return res.status(500).json({
        error: "INTERNAL_SERVER_ERROR",
        message: "Unable to create incident",
      });
    }
  });

  // List active incidents for Call Center queue
  router.get("/", async (_req, res) => {
    try {
      const { rows } = await pool.query(
        `
        SELECT
          i.id AS "incidentId",
          i.tenant_id AS "tenantId",
          t.name AS "tenantName",
          i.user_id AS "userId",
          u.full_name AS "userFullName",
          u.phone_e164 AS "userPhoneE164",
          i.incident_type AS "incidentType",
          i.trigger_channel AS "triggerChannel",
          i.status,
          i.call_mode AS "callMode",
          i.caller_verified AS "callerVerified",
          i.triggered_at AS "triggeredAt",
          loc.lat,
          loc.lng,
          loc.accuracy_meters AS "accuracyMeters",
          loc.battery_percent AS "batteryPercent",
          loc.captured_at AS "lastLocationAt"
        FROM incidents i
        JOIN tenants t ON t.id = i.tenant_id
        JOIN users u ON u.id = i.user_id
        LEFT JOIN LATERAL (
          SELECT
            ST_Y(coords::geometry) AS lat,
            ST_X(coords::geometry) AS lng,
            accuracy_meters,
            battery_percent,
            captured_at
          FROM incident_locations
          WHERE incident_id = i.id
          ORDER BY captured_at DESC, sequence_num DESC
          LIMIT 1
        ) loc ON TRUE
        WHERE i.status NOT IN ('FALSE_ALARM', 'RESOLVED')
        ORDER BY
          CASE i.status
            WHEN 'ESCALATED_NO_RESPONSE' THEN 1
            WHEN 'PENDING_VERIFICATION' THEN 2
            ELSE 3
          END,
          i.triggered_at DESC
        LIMIT 100
        `
      );

      return res.json({ incidents: rows });
    } catch (err) {
      console.error("Failed to list incidents:", err);
      return res.status(500).json({ error: "INTERNAL_SERVER_ERROR" });
    }
  });

  // Confirm dispatch (operator verifies emergency)
  router.post("/:id/confirm-dispatch", async (req, res) => {
    const parsed = confirmDispatchSchema.safeParse(req.body ?? {});
    if (!parsed.success) {
      return res.status(400).json({ error: "VALIDATION_ERROR", details: parsed.error.flatten() });
    }

    const incidentId = req.params.id;
    const { operatorId, notes } = parsed.data;

    try {
      const { rows } = await pool.query<{
        id: string;
        tenant_id: string;
        status: string;
      }>(
        `
        UPDATE incidents
        SET
          status = 'DISPATCH_CONFIRMED',
          caller_verified = TRUE,
          assigned_operator_id = COALESCE($2::uuid, assigned_operator_id),
          disposition_notes = COALESCE($3, disposition_notes)
        WHERE id = $1::uuid
          AND status IN ('PENDING_VERIFICATION', 'ESCALATED_NO_RESPONSE')
        RETURNING id, tenant_id, status
        `,
        [incidentId, operatorId ?? null, notes ?? null]
      );

      if (rows.length === 0) {
        return res.status(409).json({
          error: "INVALID_STATE_TRANSITION",
          message: "Incident not found or cannot be confirmed from its current status",
        });
      }

      await clearEscalationTimer(redis, incidentId);

      await pool.query(
        `
        INSERT INTO audit_logs (
          tenant_id, actor_id, actor_role, action, entity_type, entity_id, metadata
        )
        VALUES ($1, $2::uuid, 'OPERATOR', 'DISPATCH_CONFIRMED', 'incident', $3, $4::jsonb)
        `,
        [rows[0].tenant_id, operatorId ?? null, incidentId, JSON.stringify({ notes: notes ?? null })]
      );

      broadcastWsEvent(wss, {
        event: "incident.updated",
        incidentId,
        status: "DISPATCH_CONFIRMED",
        timestamp: new Date().toISOString(),
      });

      return res.json({ incidentId, status: "DISPATCH_CONFIRMED" });
    } catch (err) {
      console.error("Failed to confirm dispatch:", err);
      return res.status(500).json({ error: "INTERNAL_SERVER_ERROR" });
    }
  });

  // Cancel as False Alarm (verifies national_id_last4 when user has one stored)
  router.post("/:id/false-alarm", async (req, res) => {
    const parsed = falseAlarmSchema.safeParse(req.body ?? {});
    if (!parsed.success) {
      return res.status(400).json({ error: "VALIDATION_ERROR", details: parsed.error.flatten() });
    }

    const incidentId = req.params.id;
    const { actorId, actorRole, nationalIdLast4, notes } = parsed.data;

    try {
      const checkRes = await pool.query<{
        id: string;
        tenant_id: string;
        status: string;
        national_id_last4: string | null;
      }>(
        `
        SELECT i.id, i.tenant_id, i.status, u.national_id_last4
        FROM incidents i
        JOIN users u ON u.id = i.user_id
        WHERE i.id = $1::uuid
        `,
        [incidentId]
      );

      const incident = checkRes.rows[0];
      if (!incident) {
        return res.status(404).json({ error: "NOT_FOUND", message: "Incident not found" });
      }

      if (["FALSE_ALARM", "RESOLVED"].includes(incident.status)) {
        return res.status(409).json({
          error: "ALREADY_CLOSED",
          message: `Incident is already ${incident.status}`,
        });
      }

      if (
        incident.national_id_last4 &&
        nationalIdLast4 &&
        incident.national_id_last4 !== nationalIdLast4
      ) {
        return res.status(403).json({
          error: "VERIFICATION_FAILED",
          message: "National ID last 4 digits do not match",
        });
      }

      await pool.query(
        `
        UPDATE incidents
        SET
          status = 'FALSE_ALARM',
          resolved_at = NOW(),
          disposition_notes = COALESCE($2, disposition_notes)
        WHERE id = $1::uuid
        `,
        [incidentId, notes ?? null]
      );

      await clearEscalationTimer(redis, incidentId);

      await pool.query(
        `
        INSERT INTO audit_logs (
          tenant_id, actor_id, actor_role, action, entity_type, entity_id, metadata
        )
        VALUES ($1, $2::uuid, $3, 'INCIDENT_FALSE_ALARM', 'incident', $4, $5::jsonb)
        `,
        [
          incident.tenant_id,
          actorId ?? null,
          actorRole,
          incidentId,
          JSON.stringify({ notes: notes ?? null }),
        ]
      );

      broadcastWsEvent(wss, {
        event: "incident.updated",
        incidentId,
        status: "FALSE_ALARM",
        timestamp: new Date().toISOString(),
      });

      return res.json({ incidentId, status: "FALSE_ALARM" });
    } catch (err) {
      console.error("Failed to mark false alarm:", err);
      return res.status(500).json({ error: "INTERNAL_SERVER_ERROR" });
    }
  });

  return router;
}