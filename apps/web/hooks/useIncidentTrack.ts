import { useEffect, useState } from "react";
import type { Incident } from "../types/incident";

interface IncidentLocation {
  lat: number;
  lng: number;
  accuracyMeters?: number;
  speedMps?: number;
  headingDegrees?: number;
  batteryPercent?: number;
  capturedAt?: string;
}

export function useIncidentTrack(incident: Incident | null) {
  const [location, setLocation] = useState<IncidentLocation | null>(null);

  useEffect(() => {
    if (!incident) {
      setLocation(null);
      return;
    }

    if (incident.lat !== null && incident.lng !== null) {
      setLocation({
        lat: incident.lat,
        lng: incident.lng,
        accuracyMeters: incident.accuracyMeters ?? undefined,
        batteryPercent: incident.batteryPercent ?? undefined,
        capturedAt: incident.lastLocationAt ?? undefined,
      });
    } else {
      setLocation(null);
    }
  }, [incident]);

  return { location };
}
