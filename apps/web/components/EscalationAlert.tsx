import type { Incident } from "../types/incident";

interface EscalationAlertProps {
  incidents: Incident[];
}

function EscalationAlert({ incidents }: EscalationAlertProps) {
  const escalatedIncidents = incidents.filter(
    (incident) => incident.status === "ESCALATED_NO_RESPONSE",
  );

  if (escalatedIncidents.length === 0) {
    return null;
  }

  return (
    <section className="escalation-alert" role="alert">
      <h2>Escalated Incidents ({escalatedIncidents.length})</h2>

      {escalatedIncidents.map((incident) => (
        <p key={incident.incidentId}>
          {incident.userFullName} — no response received. Immediate attention
          required.
        </p>
      ))}
    </section>
  );
}

export default EscalationAlert;
