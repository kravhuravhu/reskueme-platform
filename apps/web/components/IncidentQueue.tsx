
import type { Incident } from "../types/incident";

interface IncidentQueueProps {
  incidents: Incident[];
  loading: boolean;
  error: string | null;
  selectedIncidentId: string | null;
  onSelectIncident: (incidentId: string) => void;
}

function IncidentQueue({
  incidents,
  loading,
  error,
  selectedIncidentId,
  onSelectIncident,
}: IncidentQueueProps) {
  return (
    <section className="incident-queue">
      <div className="queue-heading">
        <div>
          <span className="eyebrow">LIVE MONITORING</span>
          <h2>Active Incident Queue</h2>
        </div>
        <span className="queue-count">{incidents.length}</span>
      </div>

      {loading && incidents.length === 0 ? (
        <div className="queue-empty">
          <span className="queue-empty-icon">↻</span>
          <strong>Loading incidents...</strong>
          <p>Retrieving active emergency reports.</p>
        </div>
      ) : error && incidents.length === 0 ? (
        <div className="queue-empty queue-error" role="alert">
          <span className="queue-empty-icon">!</span>
          <strong>Unable to load incidents</strong>
          <p>{error}</p>
        </div>
      ) : incidents.length === 0 ? (
        <div className="queue-empty">
          <span className="queue-empty-icon">✓</span>
          <strong>No active incidents</strong>
          <p>
            There are currently no emergency reports in the live queue.
            New incidents will appear here when received.
          </p>
          <span className="queue-live-label">
            <span className="live-indicator" />
            Monitoring for incoming incidents
          </span>
        </div>
      ) : (
        <div className="incident-list">
          {incidents.map((incident) => (
            <button
              type="button"
              key={incident.incidentId}
              className={
                selectedIncidentId === incident.incidentId
                  ? "incident-card selected"
                  : "incident-card"
              }
              onClick={() => {
		      console.log("INCIDENT CARD CLICKED:", incident.incidentId);
		      onSelectIncident(incident.incidentId);
	      }}
            >
              <div className="queue-card-heading">
                <h3>{incident.userFullName}</h3>
		{incident.incidentId.startsWith("DEMO-") && (
			<span className="scenario-count">DEMO</span>
		)}
                <span className="queue-card-status">
                  {incident.status.replaceAll("_", " ")}
                </span>
              </div>

              <p>
                <strong>Incident:</strong> {incident.incidentType}
              </p>
              <p>
                <strong>Phone:</strong> {incident.userPhoneE164}
              </p>
              <p>
                <strong>Tenant:</strong> {incident.tenantName}
              </p>
              <p>
                <strong>Triggered:</strong>{" "}
                {new Date(incident.triggeredAt).toLocaleString()}
              </p>
            </button>
          ))}
        </div>
      )}
    </section>
  );
}

export default IncidentQueue;

