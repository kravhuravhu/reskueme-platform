
export type IncidentStatus =
  | "PENDING_VERIFICATION"
  | "ESCALATED_NO_RESPONSE"
  | "DISPATCH_CONFIRMED"
  | "FALSE_ALARM"
  | "RESOLVED";

export type IncidentType = "LIVE_SOS" | "TEST_SOS";

export type TriggerChannel = "APP_DATA" | "SMS_FALLBACK";

export type CallMode = "DIRECT_PHONE" | "IN_APP_VOIP";

export interface Incident {
  incidentId: string;
  tenantId: string;
  tenantName: string;
  userId: string;
  userFullName: string;
  userPhoneE164: string;
  incidentType: IncidentType;
  triggerChannel: TriggerChannel;
  status: IncidentStatus;
  callMode: CallMode;
  callerVerified: boolean;
  triggeredAt: string;
  lat: number | null;
  lng: number | null;
  accuracyMeters: number | null;
  batteryPercent: number | null;
  lastLocationAt: string | null;
}

export interface IncidentListResponse {
  incidents: Incident[];
}

export interface IncidentUpdatedEvent {
  event: "incident.updated" | "incident.escalated";
  incidentId: string;
  status: IncidentStatus;
  timestamp: string;
}

