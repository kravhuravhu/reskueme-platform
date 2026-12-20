import { useState } from "react";
import "./AdminDashboard.css";
import { useLiveIncidents } from "../hooks/useLiveIncidents";
import type { Incident, IncidentStatus } from "../types/incident";

type DashboardView =
  | "overview"
  | "incidents"
  | "operators"
  | "partners"
  | "tenants"
  | "signups"
  | "billing"
  | "audit";

const navigation: { id: DashboardView; label: string }[] = [
  { id: "overview", label: "Overview" },
  { id: "incidents", label: "Incidents" },
  { id: "operators", label: "Operators" },
  { id: "partners", label: "Partners" },
  { id: "tenants", label: "Tenants" },
  { id: "signups", label: "Sign-ups" },
  { id: "billing", label: "Billing" },
];

function formatStatus(status: IncidentStatus) {
  return status.replaceAll("_", " ");
}

function AdminDashboard() {
  const [activeView, setActiveView] = useState<DashboardView>("overview");
  const { incidents, loading, error, refreshIncidents } = useLiveIncidents();

  return (
    <div className="admin-dashboard">
      <aside className="admin-sidebar">
        <div className="admin-brand">
          <div className="admin-brand-name">
            Res<span>k</span>ueMe
          </div>
          <div className="admin-brand-subtitle">Admin console</div>
        </div>

        <nav className="admin-nav">
          {navigation.map((item) => (
            <button
              key={item.id}
              type="button"
              className={`admin-nav-item ${activeView === item.id ? "active" : ""}`}
              onClick={() => setActiveView(item.id)}
            >
              {item.label}
              {item.id === "incidents" && incidents.length > 0 && (
                <span className="admin-nav-badge">{incidents.length}</span>
              )}
            </button>
          ))}
        </nav>

        <button
          type="button"
          className={`admin-audit-link ${activeView === "audit" ? "active" : ""}`}
          onClick={() => setActiveView("audit")}
        >
          <span>Audit log</span>
          <small>Admin only</small>
        </button>
      </aside>

      <div className="admin-main">
        <header className="admin-topbar">
          <input
            className="admin-search"
            type="search"
            placeholder="Search incidents, members, units"
          />

          <div className="admin-topbar-right">
            <span>Admin console</span>
            <span className="admin-shift-link">ReskueMe</span>
            <button type="button" className="admin-avatar">
              AD
            </button>
          </div>
        </header>

        <main className="admin-content">
          {activeView === "overview" ? (
            <OverviewView
              incidents={incidents}
              loading={loading}
              error={error}
              onRefresh={refreshIncidents}
            />
          ) : activeView === "incidents" ? (
            <IncidentsView
              incidents={incidents}
              loading={loading}
              error={error}
              onRefresh={refreshIncidents}
            />
          ) : (
            <section className="admin-page">
              <div className="admin-breadcrumb">
                Admin console /{" "}
                {navigation.find((item) => item.id === activeView)?.label ??
                  "Audit log"}
              </div>
              <h1>
                {navigation.find((item) => item.id === activeView)?.label ??
                  "Audit log"}
              </h1>
              <p className="admin-placeholder">
                This section requires its corresponding platform data and API
                integration.
              </p>
            </section>
          )}
        </main>
      </div>
    </div>
  );
}

function OverviewView({
  incidents,
  loading,
  error,
  onRefresh,
}: {
  incidents: Incident[];
  loading: boolean;
  error: string | null;
  onRefresh: () => Promise<void>;
}) {
  const pending = incidents.filter(
    (incident) => incident.status === "PENDING_VERIFICATION",
  ).length;

  const escalated = incidents.filter(
    (incident) => incident.status === "ESCALATED_NO_RESPONSE",
  ).length;

  const dispatched = incidents.filter(
    (incident) => incident.status === "DISPATCH_CONFIRMED",
  ).length;

  const resolved = incidents.filter(
    (incident) => incident.status === "RESOLVED",
  ).length;

  const falseAlarms = incidents.filter(
    (incident) => incident.status === "FALSE_ALARM",
  ).length;

  return (
    <>
      <div className="admin-page-header">
        <div>
          <div className="admin-breadcrumb">Overview / Live platform data</div>
          <h1>Platform overview</h1>
        </div>

        <div className="admin-header-actions">
          <button
            type="button"
            className="admin-button secondary"
            onClick={() => void onRefresh()}
          >
            Refresh incidents
          </button>
        </div>
      </div>

      {error && (
        <div className="admin-card" role="alert">
          <strong>Unable to load live incidents</strong>
          <p>{error}</p>
          <small>
            Check that the backend API is running and the API URL is correct.
          </small>
        </div>
      )}

      <section className="admin-kpi-grid">
        <KpiCard
          label="Total incidents"
          value={loading ? "…" : String(incidents.length)}
          detail="Records returned by the API"
        />
        <KpiCard
          label="Pending verification"
          value={loading ? "…" : String(pending)}
          detail="Awaiting verification"
        />
        <KpiCard
          label="Escalated"
          value={loading ? "…" : String(escalated)}
          detail="Requires attention"
        />
        <KpiCard
          label="Dispatch confirmed"
          value={loading ? "…" : String(dispatched)}
          detail="Dispatch confirmations"
        />
      </section>

      <section className="admin-overview-grid">
        <div className="admin-card admin-queue-card">
          <div className="admin-card-header">
            <h2>Live incident queue</h2>
            <span className="admin-card-meta">
              {loading ? "Loading…" : `${incidents.length} incidents`}
            </span>
          </div>

          <IncidentTable incidents={incidents} loading={loading} />
        </div>

        <div className="admin-side-stack">
          <div className="admin-card">
            <div className="admin-card-header">
              <h2>Incident outcomes</h2>
            </div>

            <div className="admin-operator-row">
              <strong>Resolved</strong>
              <span>{resolved}</span>
            </div>
            <div className="admin-operator-row">
              <strong>False alarms</strong>
              <span>{falseAlarms}</span>
            </div>
            <div className="admin-operator-row">
              <strong>Pending</strong>
              <span>{pending}</span>
            </div>
            <div className="admin-operator-row">
              <strong>Escalated</strong>
              <span>{escalated}</span>
            </div>
          </div>

          <div className="admin-card">
            <div className="admin-card-header">
              <h2>Platform data</h2>
            </div>
            <p className="admin-placeholder">
              Incident data is connected to the existing API and WebSocket
              service.
            </p>
            <p className="admin-placeholder">
              Operator and partner information will appear when their
              integrations are implemented.
            </p>
          </div>
        </div>
      </section>

      <section className="admin-lower-grid">
        <div className="admin-card">
          <div className="admin-card-header">
            <h2>Incident breakdown</h2>
          </div>
          <div className="admin-partner-row">
            <span>Live SOS</span>
            <strong>
              {incidents.filter((item) => item.incidentType === "LIVE_SOS").length}
            </strong>
          </div>
          <div className="admin-partner-row">
            <span>Test SOS</span>
            <strong>
              {incidents.filter((item) => item.incidentType === "TEST_SOS").length}
            </strong>
          </div>
        </div>

        <div className="admin-card">
          <div className="admin-card-header">
            <h2>Trigger channels</h2>
          </div>
          <div className="admin-partner-row">
            <span>App data</span>
            <strong>
              {incidents.filter((item) => item.triggerChannel === "APP_DATA").length}
            </strong>
          </div>
          <div className="admin-partner-row">
            <span>SMS fallback</span>
            <strong>
              {incidents.filter((item) => item.triggerChannel === "SMS_FALLBACK").length}
            </strong>
          </div>
        </div>
      </section>
    </>
  );
}

function IncidentsView({
  incidents,
  loading,
  error,
  onRefresh,
}: {
  incidents: Incident[];
  loading: boolean;
  error: string | null;
  onRefresh: () => Promise<void>;
}) {
  return (
    <section className="admin-page">
      <div className="admin-page-header">
        <div>
          <div className="admin-breadcrumb">Admin console / Incidents</div>
          <h1>Incidents</h1>
        </div>
        <button
          type="button"
          className="admin-button secondary"
          onClick={() => void onRefresh()}
        >
          Refresh
        </button>
      </div>

      {error && <p role="alert">{error}</p>}

      <div className="admin-card">
        <IncidentTable incidents={incidents} loading={loading} />
      </div>
    </section>
  );
}

function IncidentTable({
  incidents,
  loading,
}: {
  incidents: Incident[];
  loading: boolean;
}) {
  if (loading) {
    return <p className="admin-placeholder">Loading incidents from the API…</p>;
  }

  if (incidents.length === 0) {
    return (
      <p className="admin-placeholder">
        No incidents have been returned by the platform API.
      </p>
    );
  }

  return (
    <div className="admin-table-wrap">
      <table className="admin-table">
        <thead>
          <tr>
            <th>Incident</th>
            <th>Caller</th>
            <th>Phone</th>
            <th>Tenant</th>
            <th>Type</th>
            <th>Status</th>
            <th>Verification</th>
            <th>Triggered</th>
          </tr>
        </thead>
        <tbody>
          {incidents.map((incident) => (
            <tr key={incident.incidentId}>
              <td className="admin-incident-id">{incident.incidentId}</td>
              <td>{incident.userFullName}</td>
              <td>{incident.userPhoneE164}</td>
              <td>{incident.tenantName}</td>
              <td>{incident.incidentType.replaceAll("_", " ")}</td>
              <td>
                <span
                  className={`admin-status ${incident.status.toLowerCase().replaceAll("_", "-")}`}
                >
                  {formatStatus(incident.status)}
                </span>
              </td>
              <td>{incident.callerVerified ? "Verified" : "Not verified"}</td>
              <td>{new Date(incident.triggeredAt).toLocaleString()}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function KpiCard({
  label,
  value,
  detail,
}: {
  label: string;
  value: string;
  detail: string;
}) {
  return (
    <div className="admin-card admin-kpi-card">
      <span>{label}</span>
      <strong>{value}</strong>
      <small>{detail}</small>
    </div>
  );
}

export default AdminDashboard;
