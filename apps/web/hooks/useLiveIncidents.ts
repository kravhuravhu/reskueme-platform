
import { useCallback, useEffect, useState } from "react";
import type { Incident, IncidentStatus } from "../types/incident";
import { getIncidents } from "../services/restApiClient";
import { connectWebSocket } from "../services/webSocketClient";

export function useLiveIncidents() {
  const [incidents, setIncidents] = useState<Incident[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const refreshIncidents = useCallback(async () => {
    try {
      setError(null);
      const data = await getIncidents();
      setIncidents(data);
    } catch (err) {
      setError(
        err instanceof Error ? err.message : "Unable to load incidents",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void refreshIncidents();

    const socket = connectWebSocket((data) => {
      if (data.event === "incident.created") {
        void refreshIncidents();
      }

      if (
        data.event === "incident.updated" ||
        data.event === "incident.escalated"
      ) {
        setIncidents((current) =>
          current.map((incident) =>
            incident.incidentId === data.incidentId
              ? {
                  ...incident,
                  status: data.status as IncidentStatus,
                  ...(data.event === "incident.updated" &&
                  data.status === "DISPATCH_CONFIRMED"
                    ? { callerVerified: true }
                    : {}),
                }
              : incident,
          ),
        );
      }
    }, (connected) => {
      if (!connected) {
        setError("WebSocket connection disconnected");
      }
    });

    return () => socket.close();
  }, [refreshIncidents]);

  return {
    incidents,
    loading,
    error,
    refreshIncidents,
    setIncidents,
  };
}

