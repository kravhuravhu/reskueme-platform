import { Router } from "express";
import { z } from "zod";
import { pool } from "../db/pool";
import { checkIncidentEntitlement } from "../services/entitlement";
import { findCoveringPartner } from "../services/geoMatcher";

export const incidentsRouter = Router();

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

incidentsRouter.post("/", async (req, res) => {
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
          tenant_id,
          user_id,
          incident_type,
          trigger_channel,
          status,
          call_mode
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
          incident_id,
          sequence_num,
          coords,
          accuracy_meters,
          speed_mps,
          heading_degrees,
          battery_percent,
          captured_at
        )
        VALUES (
          $1,
          1,
          ST_SetSRID(ST_MakePoint($2, $3), 4326)::geography,
          $4,
          $5,
          $6,
          $7,
          $8::timestamptz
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
        await client.query(
          `UPDATE users SET last_test_sos_at = NOW() WHERE id = $1`,
          [entitlement.user.id]
        );
      }

      await client.query("COMMIT");

      return res.status(201).json({
        incidentId: incident.id,
        tenantId: entitlement.user.tenantId,
        incidentType: input.incidentType,
        status: incident.status,
        callMode: effectiveCallMode,
        matchedPartner,
        triggeredAt: incident.triggered_at,
      });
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