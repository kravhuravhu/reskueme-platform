import "dotenv/config";
import http from "http";
import express from "express";
import cors from "cors";
import { WebSocketServer } from "ws";
import Redis from "ioredis";
import { pool } from "./db/pool";
import { incidentsRouter } from "./routes/incidents";

const app = express();
app.use(cors());
app.use(express.json());

const port = Number(process.env.PORT || 3000);
const redis = new Redis(process.env.REDIS_URL || "redis://localhost:6379", {
  lazyConnect: true,
  maxRetriesPerRequest: 2,
});

redis.on("error", (err) => {
  console.error("Redis client error:", err.message);
});

app.get("/health", async (_req, res) => {
  try {
    const dbCheck = await pool.query("SELECT PostGIS_version() AS postgis");
    let redisStatus = "disconnected";
    try {
      if (redis.status === "wait") await redis.connect();
      redisStatus = await redis.ping();
    } catch {
      redisStatus = "unreachable";
    }

    res.json({
      status: "ok",
      timestamp: new Date().toISOString(),
      db: "connected",
      postgis: dbCheck.rows[0]?.postgis ?? null,
      redis: redisStatus,
    });
  } catch (err) {
    res.status(500).json({
      status: "error",
      timestamp: new Date().toISOString(),
      message: err instanceof Error ? err.message : "Health check failed",
    });
  }
});

app.use("/api/v1/incidents", incidentsRouter);

const server = http.createServer(app);
const wss = new WebSocketServer({ server, path: "/ws" });

wss.on("connection", (socket) => {
  socket.send(
    JSON.stringify({
      event: "connected",
      service: "reskueme-api",
      timestamp: new Date().toISOString(),
    })
  );

  socket.on("message", async (raw) => {
    try {
      const data = JSON.parse(raw.toString());
      if (data?.event === "location.ping") {
        const {
          incidentId,
          sequenceNum,
          lat,
          lng,
          accuracyMeters,
          speedMps,
          headingDegrees,
          batteryPercent,
          capturedAt,
        } = data;

        if (
          typeof incidentId !== "string" ||
          typeof lat !== "number" ||
          typeof lng !== "number"
        ) {
          socket.send(
            JSON.stringify({
              event: "error",
              message: "location.ping requires incidentId, lat, and lng",
            })
          );
          return;
        }

        const seq = typeof sequenceNum === "number" ? sequenceNum : 1;
        const ts = typeof capturedAt === "string" ? capturedAt : new Date().toISOString();

        await pool.query(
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
            $2,
            ST_SetSRID(ST_MakePoint($3, $4), 4326)::geography,
            $5,
            $6,
            $7,
            $8,
            $9::timestamptz
          )
          `,
          [
            incidentId,
            seq,
            lng,
            lat,
            accuracyMeters ?? null,
            speedMps ?? null,
            headingDegrees ?? null,
            batteryPercent ?? null,
            ts,
          ]
        );

        try {
          if (redis.status === "wait") await redis.connect();
          await redis.publish(
            `incident:${incidentId}:locations`,
            JSON.stringify({
              incidentId,
              sequenceNum: seq,
              lat,
              lng,
              accuracyMeters: accuracyMeters ?? null,
              speedMps: speedMps ?? null,
              headingDegrees: headingDegrees ?? null,
              batteryPercent: batteryPercent ?? null,
              capturedAt: ts,
            })
          );
        } catch {
          // Non-fatal if pub/sub publish hiccups while DB point is saved
        }

        socket.send(
          JSON.stringify({
            event: "location.ack",
            incidentId,
            sequenceNum: seq,
            timestamp: new Date().toISOString(),
          })
        );
      }
    } catch {
      socket.send(JSON.stringify({ event: "error", message: "Invalid JSON frame" }));
    }
  });
});

server.listen(port, () => {
  console.log(`ReskueMe API listening on port ${port}`);
});