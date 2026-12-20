
import { useState, type FormEvent } from "react";

interface CallerDetails {
  fullName: string;
  phone: string;
  emergencyType: string;
  description: string;
  location: string;
  gpsCoordinates: string;
  priority: string;
}

interface UnregisteredCallerFormProps {
  onSubmit: (caller: CallerDetails) => void;
}

const initialValues: CallerDetails = {
  fullName: "",
  phone: "",
  emergencyType: "",
  description: "",
  location: "",
  gpsCoordinates: "",
  priority: "MEDIUM",
};

function UnregisteredCallerForm({ onSubmit }: UnregisteredCallerFormProps) {
  const [form, setForm] = useState<CallerDetails>(initialValues);
  const [submitted, setSubmitted] = useState(false);

  const updateField = (
    field: keyof CallerDetails,
    value: string,
  ) => {
    setForm((previous) => ({ ...previous, [field]: value }));
  };

  const handleSubmit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    setSubmitted(true);

    if (
      !form.fullName.trim() ||
      !form.phone.trim() ||
      !form.emergencyType ||
      !form.description.trim() ||
      !form.location.trim()
    ) {
      return;
    }

    onSubmit(form);
    setForm(initialValues);
    setSubmitted(false);
  };

  const handleClear = () => {
    setForm(initialValues);
    setSubmitted(false);
  };

  return (
    <section className="intake-panel">
      <div className="intake-heading">
        <div>
          <span className="eyebrow">SCENARIO 02 / MANUAL INTAKE</span>
          <h2>Unregistered Caller Intake</h2>
          <p>Capture emergency details from a caller who is not registered on ReskueMe.</p>
        </div>
        <span className="intake-badge">MANUAL REGISTRATION</span>
      </div>

      <form onSubmit={handleSubmit} noValidate>
        <div className="intake-section-title">
          <span>01</span>
          <h3>Caller Information</h3>
        </div>

        <div className="intake-grid">
          <label className="intake-field">
            Full Name *
            <input
              value={form.fullName}
              onChange={(event) => updateField("fullName", event.target.value)}
              placeholder="Enter caller's full name"
            />
            {submitted && !form.fullName.trim() && (
              <small className="field-error">Full name is required.</small>
            )}
          </label>

          <label className="intake-field">
            Contact Number *
            <input
              type="tel"
              value={form.phone}
              onChange={(event) => updateField("phone", event.target.value)}
              placeholder="e.g. 082 123 4567"
            />
            {submitted && !form.phone.trim() && (
              <small className="field-error">Contact number is required.</small>
            )}
          </label>
        </div>

        <div className="intake-section-title">
          <span>02</span>
          <h3>Emergency Details</h3>
        </div>

        <div className="intake-grid">
          <label className="intake-field">
            Emergency Type *
            <select
              value={form.emergencyType}
              onChange={(event) => updateField("emergencyType", event.target.value)}
            >
              <option value="">Select emergency type</option>
              <option value="Medical">Medical Emergency</option>
              <option value="Crime">Crime / Security Threat</option>
              <option value="Fire">Fire</option>
              <option value="Road Accident">Road Accident</option>
              <option value="Personal Safety">Personal Safety</option>
              <option value="Other">Other</option>
            </select>
            {submitted && !form.emergencyType && (
              <small className="field-error">Select an emergency type.</small>
            )}
          </label>

          <label className="intake-field">
            Priority Level
            <select
              value={form.priority}
              onChange={(event) => updateField("priority", event.target.value)}
            >
              <option value="LOW">Low</option>
              <option value="MEDIUM">Medium</option>
              <option value="HIGH">High</option>
              <option value="CRITICAL">Critical</option>
            </select>
          </label>
        </div>

        <label className="intake-field full-width">
          Incident Description *
          <textarea
            value={form.description}
            onChange={(event) => updateField("description", event.target.value)}
            placeholder="Describe what happened, the people involved and any immediate risks..."
            rows={4}
          />
          {submitted && !form.description.trim() && (
            <small className="field-error">Incident description is required.</small>
          )}
        </label>

        <div className="intake-section-title">
          <span>03</span>
          <h3>Incident Location</h3>
        </div>

        <label className="intake-field full-width">
          Reported Location *
          <input
            value={form.location}
            onChange={(event) => updateField("location", event.target.value)}
            placeholder="Street address, suburb, landmark or area"
          />
          {submitted && !form.location.trim() && (
            <small className="field-error">Incident location is required.</small>
          )}
        </label>

        <label className="intake-field full-width">
          GPS Coordinates
          <input
            value={form.gpsCoordinates}
            onChange={(event) => updateField("gpsCoordinates", event.target.value)}
            placeholder="Optional: latitude, longitude"
          />
          <small>Enter coordinates if the caller can provide them.</small>
        </label>

        <div className="intake-disclaimer">
          <strong>Operator notice</strong>
          <p>
            This is a frontend intake demonstration. Submitting this form records
            the details in the workstation activity log only. It does not create
            a live incident or dispatch emergency services.
          </p>
        </div>

        <div className="intake-actions">
          <button type="button" className="intake-clear" onClick={handleClear}>
            Clear Form
          </button>
          <button type="submit" className="intake-submit">
            Record Caller Details
          </button>
        </div>
      </form>
    </section>
  );
}

export default UnregisteredCallerForm;

