
import { useState } from "react";
import type { Incident } from "../types/incident";
import {
  confirmDispatch,
  markFalseAlarm,
} from "../services/restApiClient";

interface VerificationPanelProps {
  incident: Incident | null;
}

function VerificationPanel({ incident }: VerificationPanelProps) {
  const [notes, setNotes] = useState("");
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState<string | null>(null);

  if (!incident) {
    return (
      <section className="verification-panel">
        <h2>Incident Verification</h2>
        <p>Select an incident from the queue to view its details.</p>
      </section>
    );
  }

  const selectedIncidentId = incident.incidentId;

  const isDemo = selectedIncidentId.startsWith("DEMO-");

  const canVerify =
    incident.status === "PENDING_VERIFICATION" ||
    incident.status === "ESCALATED_NO_RESPONSE";

  const triggeredAt = new Date(incident.triggeredAt);

  const timeline = [
    {
      title: "SOS Alert Received",
      detail: `Received through ${incident.triggerChannel.replaceAll("_", " ")}`,
      time: triggeredAt.toLocaleString(),
      complete: true,
    },
    {
      title: "Incident Created",
      detail: `Reference: ${incident.incidentId}`,
      time: triggeredAt.toLocaleTimeString(),
      complete: true,
    },
    {
      title: "Caller Verification",
      detail: incident.callerVerified
        ? "Caller identity verified"
        : "Verification pending",
      time: incident.callerVerified ? "Verified" : "Awaiting action",
      complete: incident.callerVerified,
    },
    {
      title: "Emergency Dispatch",
      detail: incident.status.replaceAll("_", " "),
      time: "Pending operator action",
      complete:
        incident.status === "DISPATCH_CONFIRMED" ||
        incident.status === "RESOLVED",
    },
  ];

  async function handleDispatch() {
    if (isDemo) {
      setMessage("Demo dispatch confirmed. No real dispatch was created.");
      setNotes("");
      return;
    }

    setLoading(true);
    setMessage(null);

    try {
      await confirmDispatch(selectedIncidentId, undefined, notes);
      setMessage("Dispatch confirmed successfully.");
      setNotes("");
    } catch (error) {
      setMessage(
        error instanceof Error ? error.message : "Unable to confirm dispatch.",
      );
    } finally {
      setLoading(false);
    }
  }

  async function handleFalseAlarm() {
    if (isDemo) {
      setMessage(
        "Demo incident marked as a false alarm. No real incident was changed.",
      );
      setNotes("");
      return;
    }

    setLoading(true);
    setMessage(null);

    try {
      await markFalseAlarm(selectedIncidentId, undefined, notes);
      setMessage("Incident marked as a false alarm.");
      setNotes("");
    } catch (error) {
      setMessage(
        error instanceof Error ? error.message : "Unable to update incident.",
      );
    } finally {
      setLoading(false);
    }
  }

  return (
    <section className="verification-panel">
      <div className="verification-header">
        <div>
          <span className="eyebrow">INCIDENT MANAGEMENT</span>
          <h2>Incident Verification</h2>
        </div>

        <span className={`incident-status ${canVerify ? "pending" : "resolved"}`}>
          {incident.status.replaceAll("_", " ")}
        </span>
      </div>

      {isDemo && (
        <div className="simulation-banner">
          <strong>DEMONSTRATION INCIDENT</strong>
          <p>
            Sample subscriber and location data. No real emergency or dispatch
            is involved.
          </p>
        </div>
      )}

      <div className="subscriber-card">
        <div className="subscriber-avatar">
          {incident.userFullName.charAt(0).toUpperCase()}
        </div>

        <div>
          <span className="detail-label">
            {isDemo ? "DEMO SUBSCRIBER" : "REGISTERED SUBSCRIBER"}
          </span>
          <h3>{incident.userFullName}</h3>
          <p>{incident.tenantName}</p>
        </div>
      </div>

      <div className="verification-section">
        <h3>Caller Information</h3>

        <div className="verification-details-grid">
          <div>
            <span className="detail-label">Phone Number</span>
            <strong>{incident.userPhoneE164}</strong>
          </div>

          <div>
            <span className="detail-label">Subscriber ID</span>
            <strong>{incident.userId}</strong>
          </div>

          <div>
            <span className="detail-label">Call Mode</span>
            <strong>{incident.callMode.replaceAll("_", " ")}</strong>
          </div>

          <div>
            <span className="detail-label">Incident Type</span>
            <strong>{incident.incidentType.replaceAll("_", " ")}</strong>
          </div>

          <div>
            <span className="detail-label">Caller Verification</span>
            <strong>{incident.callerVerified ? "Verified" : "Not verified"}</strong>
          </div>

          <div>
            <span className="detail-label">Trigger Channel</span>
            <strong>{incident.triggerChannel.replaceAll("_", " ")}</strong>
          </div>
        </div>
      </div>

      <div className="verification-section">
        <h3>Emergency Location</h3>

        {incident.lat !== null && incident.lng !== null ? (
          <div className="location-details">
            <p>
              <strong>Latitude:</strong> {incident.lat}
            </p>

            <p>
              <strong>Longitude:</strong> {incident.lng}
            </p>

            <p>
              <strong>Location Accuracy:</strong>{" "}
              {incident.accuracyMeters ?? "Unknown"}
              {incident.accuracyMeters !== null ? " metres" : ""}
            </p>

            <p>
              <strong>Last Location Update:</strong>{" "}
              {incident.lastLocationAt
                ? new Date(incident.lastLocationAt).toLocaleString()
                : "Unavailable"}
            </p>

            {isDemo && (
              <p className="location-unavailable">
                These are sample Johannesburg coordinates for demonstration
                purposes only.
              </p>
            )}
          </div>
        ) : (
          <p className="location-unavailable">
            GPS location is currently unavailable for this incident.
          </p>
        )}
      </div>

      <div className="verification-section">
        <h3>Device Information</h3>

        <div className="verification-details-grid">
          <div>
            <span className="detail-label">Battery Level</span>
            <strong>
              {incident.batteryPercent !== null
                ? `${incident.batteryPercent}%`
                : "Unavailable"}
            </strong>
          </div>

          <div>
            <span className="detail-label">Incident Reference</span>
            <strong>{incident.incidentId}</strong>
          </div>
        </div>
      </div>

      <div className="verification-section">
        <h3>Incident Timeline</h3>

        <div className="incident-timeline">
          {timeline.map((item, index) => (
            <div className="timeline-item" key={item.title}>
              <div
                className={`timeline-marker ${item.complete ? "complete" : ""}`}
              >
                {item.complete ? "✓" : index + 1}
              </div>

              <div className="timeline-content">
                <strong>{item.title}</strong>
                <p>{item.detail}</p>
                <span>{item.time}</span>
              </div>
            </div>
          ))}
        </div>
      </div>

      {canVerify && (
        <div className="verification-section">
          <h3>Operator Assessment</h3>

          <label htmlFor="incident-notes">Operator Notes</label>

          <textarea
            id="incident-notes"
            value={notes}
            onChange={(event) => setNotes(event.target.value)}
            placeholder="Record verification details and operator observations..."
            maxLength={1000}
          />

          <div className="verification-actions">
            <button
              type="button"
              onClick={handleDispatch}
              disabled={loading}
            >
              {loading ? "Processing..." : "Confirm Dispatch"}
            </button>

            <button
              type="button"
              onClick={handleFalseAlarm}
              disabled={loading}
            >
              {loading ? "Processing..." : "Mark False Alarm"}
            </button>
          </div>
        </div>
      )}

      {message && <p role="status">{message}</p>}
    </section>
  );
}

export default VerificationPanel;

