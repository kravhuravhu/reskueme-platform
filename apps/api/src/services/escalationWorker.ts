import { WebSocket, WebSocketServer } from "ws";
import Redis from "ioredis";
import { pool } from "../db/pool";

export function broadcastWsEvent(wss: WebSocketServer, payload: Record<string, unknown>): void {
  const message = JSON.stringify(payload);
  wss.clients.forEach((client) => {
    if (client.readyState === WebSocket.OPEN) {
      client.send(message);
    }
  });
}

export async function scheduleEscalationTimer(
  redis: Redis,
  incidentId: string,
  timeoutSeconds: number
): Promise<void> {
  try {
    if (redis.status === "wait") await redis.connect();
    await redis.set(`incident:esc:${incidentId}`, "1", "EX", timeoutSeconds);
  } catch (err) {
    console.error("Failed to set Redis escalation key:", err);
  }
}

export async function clearEscalationTimer(redis: Redis, incidentId: string): Promise<void> {
  try {
    if (redis.status === "wait") await redis.connect();
    await redis.del(`incident:esc:${incidentId}`);
  } catch {
    // Safe to ignore; DB status check guards transitions
  }
}

export function startEscalationWatcher(wss: WebSocketServer): NodeJS.Timeout {
  return setInterval(async () => {
    try {
      const { rows } = await pool.query<{
        id: string;
        tenant_id: string;
        user_id: string;
        incident_type: string;
        triggered_at: string;
      }>(
        `
        UPDATE incidents i
        SET status = 'ESCALATED_NO_RESPONSE'
        FROM tenants t
        WHERE i.tenant_id = t.id
          AND i.status = 'PENDING_VERIFICATION'
          AND i.triggered_at + make_interval(secs => COALESCE(t.call_timeout_seconds, 25)) <= NOW()
        RETURNING i.id, i.tenant_id, i.user_id, i.incident_type, i.triggered_at
        `
      );

      for (const inc of rows) {
        await pool.query(
          `
          INSERT INTO audit_logs (
            tenant_id, actor_role, action, entity_type, entity_id, metadata
          )
          VALUES ($1, 'SYSTEM', 'INCIDENT_ESCALATED_NO_RESPONSE', 'incident', $2, $3::jsonb)
          `,
          [
            inc.tenant_id,
            inc.id,
            JSON.stringify({ reason: "CALL_TIMEOUT_EXCEEDED", triggeredAt: inc.triggered_at }),
          ]
        );

        broadcastWsEvent(wss, {
          event: "incident.escalated",
          incidentId: inc.id,
          tenantId: inc.tenant_id,
          status: "ESCALATED_NO_RESPONSE",
          timestamp: new Date().toISOString(),
        });
      }
    } catch (err) {
      console.error("Escalation watcher error:", err);
    }
  }, 2000);
}