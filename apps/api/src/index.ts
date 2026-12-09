import "dotenv/config";
import http from "http";
import express from "express";
import cors from "cors";
import { WebSocketServer } from "ws";
import { Pool } from "pg";
import Redis from "ioredis";

const app = express();
app.use(cors());
app.use(express.json());

const port = Number(process.env.PORT || 3000);
const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const redis = new Redis(process.env.REDIS_URL || "redis://localhost:6379", {
  lazyConnect: true,
  maxRetriesPerRequest: 2,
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

  socket.on("message", (raw) => {
    try {
      const data = JSON.parse(raw.toString());
      if (data?.event === "location.ping") {
        // validate payload, persist to incident_locations, and fan out to Call Center
        socket.send(
          JSON.stringify({
            event: "location.ack",
            sequence: data.sequence ?? null,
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