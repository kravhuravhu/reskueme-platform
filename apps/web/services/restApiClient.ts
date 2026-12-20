
import type {
  Incident,
  IncidentListResponse,
} from "../types/incident";

const API_BASE_URL =
  import.meta.env.VITE_API_BASE_URL ||
  "http://localhost:3000/api/v1";

async function request<T>(
  endpoint: string,
  options: RequestInit = {},
): Promise<T> {
  const response = await fetch(`${API_BASE_URL}${endpoint}`, {
    ...options,
    headers: {
      "Content-Type": "application/json",
      ...options.headers,
    },
  });

  if (!response.ok) {
    const error = await response.json().catch(() => ({}));

    throw new Error(
      error.message || `API request failed: ${response.status}`,
    );
  }

  return response.json() as Promise<T>;
}

export async function getIncidents(): Promise<Incident[]> {
  const data = await request<IncidentListResponse>("/incidents");
  return data.incidents;
}

export async function confirmDispatch(
  incidentId: string,
  operatorId?: string,
  notes?: string,
) {
  return request<{ incidentId: string; status: string }>(
    `/incidents/${incidentId}/confirm-dispatch`,
    {
      method: "POST",
      body: JSON.stringify({ operatorId, notes }),
    },
  );
}

export async function markFalseAlarm(
  incidentId: string,
  actorId?: string,
  notes?: string,
) {
  return request<{ incidentId: string; status: string }>(
    `/incidents/${incidentId}/false-alarm`,
    {
      method: "POST",
      body: JSON.stringify({
        actorId,
        actorRole: "OPERATOR",
        notes,
      }),
    },
  );
}

