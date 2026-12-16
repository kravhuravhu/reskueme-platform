import type { Incident } from "../types/incident";
import { useIncidentTrack } from "../hooks/useIncidentTrack";

interface LiveTacticalMapProps {
  incident: Incident | null;
}

function LiveTacticalMap({ incident }: LiveTacticalMapProps) {
  const { location } = useIncidentTrack(incident);

  if (!incident) {
    return (
      <section className="live-tactical-map">
        <h2>Live Tactical Map</h2>
        <p>Select an incident to view its location.</p>
      </section>
    );
  }

  return (
    <section className="live-tactical-map">
      <h2>Live Tactical Map</h2>

      {location ? (
        <>
          <p>
            <strong>Latitude:</strong> {location.lat}
          </p>

          <p>
            <strong>Longitude:</strong> {location.lng}
          </p>

          <p>
            <strong>Accuracy:</strong>{" "}
            {location.accuracyMeters ?? "Not available"} metres
          </p>

          <p>
            <strong>Battery:</strong>{" "}
            {location.batteryPercent !== undefined
              ? `${location.batteryPercent}%`
              : "Not available"}
          </p>

          <p>
            <strong>Last Update:</strong>{" "}
            {location.capturedAt
              ? new Date(location.capturedAt).toLocaleString()
              : "Not available"}
          </p>

          <a
            href={`https://www.google.com/maps?q=${location.lat},${location.lng}`}
            target="_blank"
            rel="noopener noreferrer"
          >
            View Location on Google Maps
          </a>
        </>
      ) : (
        <p>No GPS coordinates available for this incident.</p>
      )}
    </section>
  );
}

export default LiveTacticalMap;
