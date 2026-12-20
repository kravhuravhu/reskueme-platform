
import { useState, type FormEvent } from "react";

interface PartnerFailurePanelProps {
  onRecord: (message: string) => void;
}

function PartnerFailurePanel({ onRecord }: PartnerFailurePanelProps) {
  const [partner, setPartner] = useState("");
  const [reference, setReference] = useState("");
  const [failureReason, setFailureReason] = useState("");
  const [operatorNotes, setOperatorNotes] = useState("");
  const [failureDetected, setFailureDetected] = useState(false);
  const [fallbackCompleted, setFallbackCompleted] = useState(false);

  const handleFailure = () => {
    setFailureDetected(true);
    setFallbackCompleted(false);
    onRecord("Simulated partner API failure detected. Manual fallback required.");
  };

  const handleFallback = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();

    if (!partner.trim() || !reference.trim() || !failureReason.trim()) {
      return;
    }

    setFallbackCompleted(true);
    onRecord(
      `Manual fallback recorded for ${partner}. Reference: ${reference}. Notes: ${operatorNotes || "No additional notes"}.`,
    );
  };

  return (
    <section className="partner-panel">
      <div className="partner-heading">
        <div>
          <span className="eyebrow">SCENARIO 03 / INTEGRATION FAILURE</span>
          <h2>Partner API Failure</h2>
          <p>Manage emergency response when a partner integration becomes unavailable.</p>
        </div>
        <span className="partner-status">
          {failureDetected ? "FAILURE DETECTED" : "AWAITING TEST"}
        </span>
      </div>

      {!failureDetected ? (
        <div className="partner-intro">
          <div className="partner-alert-icon">!</div>
          <div>
            <h3>Integration monitoring</h3>
            <p>
              Run a frontend demonstration to display the partner failure
              workflow. This does not contact an actual partner API.
            </p>
          </div>
          <button type="button" className="partner-detect-button" onClick={handleFailure}>
            Simulate API Failure
          </button>
        </div>
      ) : (
        <>
          <div className="partner-failure-alert">
            <strong>Partner integration unavailable</strong>
            <p>
              The simulated partner service has failed to respond. Follow the
              manual fallback procedure and document the operator's actions.
            </p>
          </div>

          <div className="partner-section-title">
            <span>01</span>
            <h3>Failure Information</h3>
          </div>

          <form onSubmit={handleFallback}>
            <div className="partner-form-grid">
              <label>
                Partner Service *
                <input
                  value={partner}
                  onChange={(event) => setPartner(event.target.value)}
                  placeholder="Enter partner service name"
                  required
                />
              </label>

              <label>
                Incident Reference *
                <input
                  value={reference}
                  onChange={(event) => setReference(event.target.value)}
                  placeholder="Enter incident reference"
                  required
                />
              </label>
            </div>

            <label className="partner-full-field">
              Failure Reason *
              <select
                value={failureReason}
                onChange={(event) => setFailureReason(event.target.value)}
                required
              >
                <option value="">Select failure reason</option>
                <option value="Connection timeout">Connection timeout</option>
                <option value="Service unavailable">Service unavailable</option>
                <option value="Authentication failure">Authentication failure</option>
                <option value="Invalid response">Invalid response</option>
                <option value="Unknown error">Unknown error</option>
              </select>
            </label>

            <label className="partner-full-field">
              Operator Notes
              <textarea
                value={operatorNotes}
                onChange={(event) => setOperatorNotes(event.target.value)}
                placeholder="Record the actions taken and any relevant information..."
                rows={4}
              />
            </label>

            <div className="partner-section-title">
              <span>02</span>
              <h3>Manual Fallback Procedure</h3>
            </div>

            <ol className="fallback-steps">
              <li>Verify the emergency information received.</li>
              <li>Use the approved alternative communication channel.</li>
              <li>Contact the appropriate emergency response partner.</li>
              <li>Document the response and outcome.</li>
            </ol>

            <div className="partner-demo-notice">
              <strong>Demonstration only</strong>
              <p>
                Recording this fallback updates the local workstation activity
                log. It does not contact emergency services or dispatch units.
              </p>
            </div>

            <div className="partner-actions">
              <button
                type="button"
                className="partner-reset-button"
                onClick={() => {
                  setFailureDetected(false);
                  setFallbackCompleted(false);
                  setPartner("");
                  setReference("");
                  setFailureReason("");
                  setOperatorNotes("");
                }}
              >
                Reset Scenario
              </button>

              <button type="submit" className="partner-complete-button">
                Record Manual Fallback
              </button>
            </div>
          </form>

          {fallbackCompleted && (
            <div className="partner-success">
              Manual fallback details recorded in the activity log.
            </div>
          )}
        </>
      )}
    </section>
  );
}

export default PartnerFailurePanel;

