
import { useState } from "react";
import IncidentQueue from "../components/IncidentQueue";
import VerificationPanel from "../components/VerificationPanel";
import EscalationAlert from "../components/EscalationAlert";
import LiveTacticalMap from "../components/LiveTacticalMap";
import { useLiveIncidents } from "../hooks/useLiveIncidents";
import UnregisteredCallerForm from "../components/UnregisteredCallerForm";
import PartnerFailurePanel from "../components/PartnerFailurePanel";
import type { Incident } from "../types/incident";

type Tab = "WORKSTATION" | "ALL_SCENARIOS";
type ScenarioId = "B2C" | "UNREGISTERED" | "PARTNER_FAILURE";

const scenarios = [
  {
    id: "B2C" as const,
    number: "01",
    title: "Registered Subscriber SOS",
    category: "B2C EMERGENCY",
    description:
      "A registered subscriber triggers an SOS. The operator verifies the caller, reviews GPS information and coordinates a response.",
    steps: ["Incoming SOS", "Verify caller", "Review GPS location", "Coordinate dispatch"],
  },
  {
    id: "UNREGISTERED" as const,
    number: "02",
    title: "Unregistered Caller",
    category: "MANUAL INTAKE",
    description:
      "An emergency call is received from someone who is not registered on the ReskueMe platform. The operator captures the caller's details.",
    steps: ["Receive call", "Capture caller details", "Record incident", "Escalate for assistance"],
  },
  {
    id: "PARTNER_FAILURE" as const,
    number: "03",
    title: "Partner API Failure",
    category: "FALLBACK RESPONSE",
    description:
      "A partner integration is unavailable. The operator follows the manual fallback process and records the response.",
    steps: ["Detect integration failure", "Notify operator", "Use manual fallback", "Record outcome"],
  },
];

function CallCenter() {
  const { incidents, loading, error } = useLiveIncidents();

  const [selectedIncidentId, setSelectedIncidentId] = useState<string | null>(null);
  const [demoIncident, setDemoIncident] = useState<Incident | null>(null);
  const [availability, setAvailability] = useState("AVAILABLE");
  const [activeTab, setActiveTab] = useState<Tab>("WORKSTATION");
  const [activeScenario, setActiveScenario] = useState<ScenarioId>("B2C");
  const [activity, setActivity] = useState<string[]>([
    "Call centre workstation opened.",
  ]);
  const [showAdmin, setShowAdmin] = useState(false);
  const [showSimulation, setShowSimulation] = useState(false);

  const selectedIncident =
    selectedIncidentId === demoIncident?.incidentId
      ? demoIncident
      : incidents.find((incident) => incident.incidentId === selectedIncidentId) ?? null;

  const selectedScenario = scenarios.find(
    (scenario) => scenario.id === activeScenario,
  )!;

  const addActivity = (message: string) => {
    setActivity((previous) => [
      `${new Date().toLocaleTimeString()} — ${message}`,
      ...previous,
    ]);
  };

  const simulateSOS = () => {
  const timestamp = new Date().toISOString();

  const demo: Incident = {
    incidentId: `DEMO-${Date.now()}`,
    tenantId: "demo-tenant",
    tenantName: "ReskueMe Demonstration",
    userId: "demo-subscriber-001",
    userFullName: "Demo Subscriber",
    userPhoneE164: "+27123456789",
    incidentType: "TEST_SOS",
    triggerChannel: "APP_DATA",
    status: "PENDING_VERIFICATION",
    callMode: "IN_APP_VOIP",
    callerVerified: false,
    triggeredAt: timestamp,
    lat: -26.2041,
    lng: 28.0473,
    accuracyMeters: 12,
    batteryPercent: 78,
    lastLocationAt: timestamp,
  };

  setDemoIncident(demo);
  setSelectedIncidentId(demo.incidentId);
  setActiveTab("WORKSTATION");
  setShowSimulation(true);

  addActivity(
    "Demonstration SOS added to the queue. No real incident or dispatch was created.",
  );
};

  return (
    <main className="call-center">
      <header className="topbar">
        <div className="brand">
          <div className="brand-mark">R</div>
          <div>
            <h1>ReskueMe</h1>
            <span>EMERGENCY RESPONSE PLATFORM</span>
          </div>
        </div>

        <div className="operator-info">
          <div className="operator-avatar">OP</div>
          <div>
            <strong>Call Centre Operator</strong>
            <span>Emergency Response Desk</span>
          </div>
        </div>

        <label className="availability-control">
          <span>Availability</span>
          <select
            value={availability}
            onChange={(event) => setAvailability(event.target.value)}
          >
            <option value="AVAILABLE">Available</option>
            <option value="BUSY">Busy</option>
            <option value="UNAVAILABLE">Unavailable</option>
          </select>
        </label>

        <nav className="topbar-actions">
          <button
            className={activeTab === "WORKSTATION" ? "nav-tab active" : "nav-tab"}
            onClick={() => setActiveTab("WORKSTATION")}
          >
            Workstation
          </button>
          <button
            className={activeTab === "ALL_SCENARIOS" ? "nav-tab active" : "nav-tab"}
            onClick={() => setActiveTab("ALL_SCENARIOS")}
          >
            All Scenarios
          </button>
        </nav>

        <div className="header-actions">
          <button className="secondary-button" onClick={simulateSOS}>
            + Simulate SOS
          </button>
          <button className="secondary-button" onClick={() => setShowAdmin(true)}>
            Admin Console
          </button>
        </div>
      </header>

      <section className="dashboard-heading">
        <div>
          <span className="eyebrow">OPERATIONS / CALL CENTRE</span>
          <h2>Emergency Response Console</h2>
          <p>Monitor incidents, verify callers and coordinate emergency response.</p>
        </div>
        <div className="dashboard-status">
          <span className="live-indicator" />
          Live incident monitoring
        </div>
      </section>

      <EscalationAlert incidents={demoIncident ? [demoIncident, ...incidents] : incidents} />

      <section className="dashboard-summary">
        <article className="summary-card">
          <span>Total Incidents</span>
          <strong>{incidents.length}</strong>
        </article>
        <article className="summary-card">
          <span>Pending Verification</span>
          <strong>{incidents.filter((item) => item.status === "PENDING_VERIFICATION").length}</strong>
        </article>
        <article className="summary-card">
          <span>Escalated</span>
          <strong>{incidents.filter((item) => item.status === "ESCALATED_NO_RESPONSE").length}</strong>
        </article>
        <article className="summary-card">
          <span>Dispatch Confirmed</span>
          <strong>{incidents.filter((item) => item.status === "DISPATCH_CONFIRMED").length}</strong>
        </article>
      </section>

      {showSimulation && (
        <section className="simulation-banner">
          <div>
            <strong>Frontend SOS demonstration</strong>
            <p>This is a local UI preview only. No real incident or dispatch has been created.</p>
          </div>
          <button onClick={() => setShowSimulation(false)}>Dismiss</button>
        </section>
      )}

      {activeTab === "WORKSTATION" ? (
        <>
          <section className="call-center-layout">
            <aside className="queue-column">
              <IncidentQueue
                incidents={demoIncident ? [demoIncident, ...incidents] : incidents}
                loading={loading}
                error={error}
                selectedIncidentId={selectedIncidentId}
                onSelectIncident={setSelectedIncidentId}
              />
            </aside>

            <div className="incident-details">
              <VerificationPanel incident={selectedIncident} />
              <LiveTacticalMap incident={selectedIncident} />
            </div>
          </section>

          <section className="activity-panel">
            <div className="section-heading">
              <div>
                <span className="eyebrow">OPERATIONS LOG</span>
                <h2>Recent Activity</h2>
              </div>
              <span className="activity-count">{activity.length} events</span>
            </div>
            <ul className="activity-list">
              {activity.map((entry, index) => (
                <li key={`${entry}-${index}`}>{entry}</li>
              ))}
            </ul>
          </section>
        </>
      ) : (
        <section className="scenarios-workspace">
          <div className="section-heading">
            <div>
              <span className="eyebrow">CALL CENTRE OPERATIONS</span>
              <h2>Scenario Management</h2>
              <p>Explore the emergency response workflows.</p>
            </div>
            <span className="scenario-count">03 Scenarios</span>
          </div>

          <div className="scenario-layout">
            <aside className="scenario-list">
              {scenarios.map((scenario) => (
                <button
                  key={scenario.id}
                  className={
                    activeScenario === scenario.id
                      ? "scenario-card selected"
                      : "scenario-card"
                  }
                  onClick={() => setActiveScenario(scenario.id)}
                >
                  <span className="scenario-number">{scenario.number}</span>
                  <span className="scenario-card-content">
                    <small>{scenario.category}</small>
                    <strong>{scenario.title}</strong>
                    <span>{scenario.description}</span>
                  </span>
                  <span className="scenario-arrow">→</span>
                </button>
              ))}
            </aside>

            <article className="scenario-detail">
              <span className="eyebrow">{selectedScenario.category}</span>
              <h2>{selectedScenario.title}</h2>
              <p>{selectedScenario.description}</p>

              <h3>Response workflow</h3>
              <ol className="scenario-steps">
                {selectedScenario.steps.map((step, index) => (
                  <li key={step}>
                    <span>{index + 1}</span>
                    {step}
                  </li>
                ))}
              </ol>

              {activeScenario === "B2C" && (
                <div className="scenario-note">
                  <strong>Registered subscriber workflow</strong>
                  <p>Review live incidents in the Workstation to access actual caller verification and GPS information.</p>
                </div>
              )}

              {activeScenario === "UNREGISTERED" && (
		      <UnregisteredCallerForm
		      onSubmit={(caller) => {
			      addActivity(
				      `Unregistered caller recorded: ${caller.fullName} | ${caller.emergencyType} | ${caller.priority} priority.`,
			      );
		      }}
		      />
	      )}

              {activeScenario === "PARTNER_FAILURE" && (
		      <PartnerFailurePanel
		      onRecord={(message) => addActivity(message)}
		      />
	      )}

              <button
                className="primary-button"
                onClick={() => {
                  setActiveTab("WORKSTATION");
                  addActivity(`Opened ${selectedScenario.title} workflow.`);
                }}
              >
                Open Workstation
              </button>
            </article>
          </div>
        </section>
      )}

      <footer className="dashboard-footer">
        <span>ReskueMe Emergency Response Platform</span>
        <span>Call Centre Operations</span>
      </footer>

      {showAdmin && (
        <div className="modal-overlay" role="presentation">
          <section className="admin-modal" role="dialog" aria-modal="true" aria-labelledby="admin-title">
            <button className="modal-close" onClick={() => setShowAdmin(false)}>×</button>
            <span className="eyebrow">PLATFORM SETTINGS</span>
            <h2 id="admin-title">Admin Console</h2>
            <p>Operator interface settings and workstation information.</p>
            <div className="admin-detail">
              <span>Operator status</span>
              <strong>{availability}</strong>
            </div>
            <div className="admin-detail">
              <span>Current view</span>
              <strong>{activeTab === "WORKSTATION" ? "Workstation" : "All Scenarios"}</strong>
            </div>
            <button className="primary-button" onClick={() => setShowAdmin(false)}>
              Close Console
            </button>
          </section>
        </div>
      )}
    </main>
  );
}

export default CallCenter;

