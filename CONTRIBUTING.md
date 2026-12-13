# Project Structure, Developer Responsibilities & Engineering Workflow

## 1\. Project Directory Structure (Isolated Workspaces)

The repository must maintain strict separation between mobile, web, and backend applications.

Do not place mobile or web source files in the repository root.

Each project must remain isolated in its dedicated directory:

- `apps/mobile` — Khuliso (Mobile Developer)
- `apps/web` — Idah (Web Developer)
- `apps/api` — Backend (Backend Developer/Team)

### 1.1 Khuliso — Mobile Client (apps/mobile — Flutter / Dart)

Khuliso is exclusively responsible for mobile application development.

text

```
apps/mobile/
├── .env.example
├── pubspec.yaml
├── android/
│   └── app/src/main/
│       └── AndroidManifest.xml
├── ios/
│   └── Runner/
│       └── Info.plist
└── lib/
    ├── main.dart
    ├── config/
    │   └── env.dart
    ├── models/
    │   ├── incident.dart
    │   ├── location_ping.dart
    │   └── user_profile.dart
    ├── services/
    │   ├── api_client.dart
    │   ├── ws_service.dart
    │   ├── location_service.dart
    │   └── call_service.dart
    ├── state/
    │   └── sos_controller.dart
    └── screens/
        ├── home_sos_screen.dart
        ├── active_sos_screen.dart
        └── false_alarm_modal.dart
```

**File responsibilities:**

| File | Responsibility |
| --- | --- |
| `.env.example` | Template for API\_BASE\_URL and WS\_URL. Never commit actual `.env` files. |
| `pubspec.yaml` | Flutter dependencies: http, web\_socket\_channel, geolocator, permission\_handler, url\_launcher. |
| `main.dart` | Application bootstrap, initialization, and theme. |
| `config/env.dart` | Typed environment configuration for API and WebSocket URLs. |
| `models/incident.dart` | Incident model, IncidentType (LIVE\_SOS / TEST\_SOS), and CallMode. |
| `models/location_ping.dart` | GPS breadcrumb payload: lat, lng, accuracy, speed, heading, battery, sequenceNum. |
| `models/user_profile.dart` | Tenant type (B2B\_EMPLOYEE / B2C\_INDIVIDUAL), roster, and Test SOS quota state. |
| `services/api_client.dart` | Typed HTTP client for `/api/v1/incidents` and `/false-alarm`. |
| `services/ws_service.dart` | Reconnecting WebSocket client for the `/ws` location.ping stream. |
| `services/location_service.dart` | GPS tracking, offline location queue, and sequential message delivery. |
| `services/call_service.dart` | DIRECT\_PHONE tel: launcher versus IN\_APP\_VOIP handoff. |
| `state/sos_controller.dart` | SOS state machine: IDLE → TRIGGERING → ACTIVE\_SOS → FALSE\_ALARM / RESOLVED. |
| `screens/home_sos_screen.dart` | Hold-to-trigger Live SOS and Monthly Test SOS button. |
| `screens/active_sos_screen.dart` | Live SOS status, 25-second escalation indicator, and partner ETA. |
| `screens/false_alarm_modal.dart` | False-alarm verification using national\_id\_last4 or duress PIN. |

**Required Flutter dependencies:**

- http
- web\_socket\_channel
- geolocator
- permission\_handler
- url\_launcher

**Platform requirements:**

Android:

- ACCESS\_FINE\_LOCATION
- Appropriate background location permissions
- CALL\_PHONE only if required by the implemented calling workflow

iOS:

- Location usage descriptions in Info.plist.
- Appropriate background location configuration.
- VoIP background capabilities only if supported by the actual VoIP implementation.

---

### 1.2 Idah — Call Center & Admin Portal (apps/web — React + TypeScript)

Idah is exclusively responsible for web application development.

text

```
apps/web/
├── .env.example
├── package.json
├── tsconfig.json
├── vite.config.ts
└── src/
    ├── main.tsx
    ├── App.tsx
    ├── config/
    │   └── env.ts
    ├── types/
    │   ├── incident.ts
    │   └── tenant.ts
    ├── services/
    │   ├── api.ts
    │   └── wsClient.ts
    ├── hooks/
    │   ├── useLiveIncidents.ts
    │   └── useIncidentTrack.ts
    ├── components/
    │   ├── IncidentQueue.tsx
    │   ├── LiveTacticalMap.tsx
    │   ├── VerificationPanel.tsx
    │   └── EscalationAlert.tsx
    └── pages/
        ├── CallCenterPage.tsx
        ├── TenantPortalPage.tsx
        └── AuditLogPage.tsx
```

**File responsibilities:**

| File | Responsibility |
| --- | --- |
| `.env.example` | Template for VITE\_API\_BASE\_URL and VITE\_WS\_URL. |
| `package.json` | React, React Router, Leaflet, Lucide React, and other web dependencies. |
| `tsconfig.json` | Strict TypeScript configuration. |
| `vite.config.ts` | Vite configuration with production output to dist/ for NGINX deployment (node29467). |
| `main.tsx` | React application entry point. |
| `App.tsx` | Route configuration and access separation between Call Center (/pages) and Admin Portal (/portal). |
| `config/env.ts` | Typed VITE\_API\_BASE\_URL and VITE\_WS\_URL configuration. |
| `types/incident.ts` | Incident statuses, LocationPing, and MatchedPartner types. |
| `types/tenant.ts` | B2B tenant, user roster, and subscription types. |
| `services/api.ts` | REST client for incidents, confirm-dispatch, and false-alarm endpoints. |
| `services/wsClient.ts` | WebSocket subscriber for live incident and GPS breadcrumb updates. |
| `hooks/useLiveIncidents.ts` | Real-time incident queue and 25-second escalation countdown. |
| `hooks/useIncidentTrack.ts` | Moving GPS breadcrumb trail state per active incident. |
| `components/IncidentQueue.tsx` | Prioritized alert list, with ESCALATED\_NO\_RESPONSE pinned to the top. |
| `components/LiveTacticalMap.tsx` | Leaflet map showing moving GPS trail, accuracy circle, and partner zone. |
| `components/VerificationPanel.tsx` | Operator controls for Confirm Dispatch versus False Alarm, including ID last-four verification. |
| `components/EscalationAlert.tsx` | Audio and visual urgency banner when escalation conditions are met. |
| `pages/CallCenterPage.tsx` | Main operator console: pages.reskueme.nkscapital.co.za. |
| `pages/TenantPortalPage.tsx` | B2B HR roster and seat management: portal.reskueme.nkscapital.co.za. |
| `pages/AuditLogPage.tsx` | Read-only compliance and incident history view. |

**Required web dependencies:**

- react
- react-dom
- react-router-dom
- leaflet
- lucide-react

---

## 2\. Developer Responsibilities & Workspace Isolation

The following assignments are mandatory.

| Developer | Assigned application | Permitted workspace |
| --- | --- | --- |
| Khuliso | Mobile Client | `apps/mobile/` |
| Idah | Web Client | `apps/web/` |
| Backend Developer/Team | API | `apps/api/` |

### Khuliso — Mobile Developer

Khuliso must:

1. Work strictly inside `apps/mobile/`.
2. Implement Flutter screens and mobile application functionality.
3. Integrate the REST API using environment configuration.
4. Implement GPS location tracking and WebSocket connectivity.
5. Implement offline location buffering and reconnection.
6. Implement SOS triggering and false-alarm workflows.
7. Implement supported calling functionality.
8. Test Android and iOS functionality.
9. Submit changes through feature branches and pull requests.

### Idah — Web Developer

Idah must:

1. Work strictly inside `apps/web/`.
2. Implement the React and TypeScript application.
3. Build the Call Center operator console.
4. Implement the Admin and Tenant Portal.
5. Integrate REST API and WebSocket services.
6. Implement the live incident queue.
7. Implement the Leaflet tactical map.
8. Implement escalation alerts and operator verification.
9. Build the audit log and compliance views.
10. Submit changes through feature branches and pull requests.

### Shared Restrictions

Neither Khuliso nor Idah may:

- Place application source files in the repository root.
- Create root-level `package.json` or `pubspec.yaml`.
- Modify `apps/api/` without backend coordination.
- Modify `infra/` without infrastructure/backend coordination.
- Change shared API contracts without communicating with the backend team.
- Commit secrets, credentials, or production environment files.

---

## 3\. Engineering & Git Workflow Rules

These rules apply to Khuliso, Idah, and all other contributors.

### 3.1 Workspace Isolation

- Khuliso works strictly inside `apps/mobile/`.
- Idah works strictly inside `apps/web/`.
- Backend developers work inside `apps/api/`.
- Infrastructure changes must be coordinated with the responsible team.
- Never move project-specific configuration into the repository root.

### 3.2 Git Branching & Pull Requests

Never push directly to `main` or `develop`.

All development must follow this workflow:

1. Start from the latest `develop` branch.
2. Create a feature branch.
3. Implement one scoped feature.
4. Test the changes locally.
5. Commit and push the feature branch.
6. Open a pull request targeting `develop`.
7. Wait for review and approval.
8. Merge only after required checks pass.

**Branch naming convention:**

text

```
feat/<area>-<short-name>
```

Examples:

text

```
feat/mobile-sos-trigger
feat/mobile-gps-tracking
feat/mobile-offline-queue
feat/web-live-map
feat/web-incident-queue
feat/web-tenant-portal
feat/web-escalation-alert
```

Bug fixes:

text

```
fix/<area>-<short-description>
```

Examples:

text

```
fix/mobile-location-reconnect
fix/web-incident-sorting
```

Never merge unreviewed changes directly into production branches.

---

## 4\. Secrets & Environment Variables

Never commit:

- `.env`
- `.env.local`
- API keys
- Database credentials
- JWT secrets
- Production access tokens
- Test account passwords
- Private certificates

Only commit environment templates containing placeholder values.

### Mobile Environment

Location: `apps/mobile/.env.example`

env

```
API_BASE_URL=https://api.example.com
WS_URL=wss://api.example.com/ws
```

The Flutter application must load these values through:

text

```
lib/config/env.dart
```

### Web Environment

Location: `apps/web/.env.example`

env

```
VITE_API_BASE_URL=https://api.example.com
VITE_WS_URL=wss://api.example.com/ws
```

The React application must load these values through:

text

```
src/config/env.ts
```

**Important:** Production and development hosts must always come from environment configuration.

Never hardcode IP addresses, API hosts, or WebSocket URLs inside application components.

---

## 5\. Domain & Data Standards

All applications must follow the same backend data standards.

### 5.1 Phone Numbers

- Use E.164 format.
- South African numbers must use the `+27` country code.
- Validate phone numbers before transmission.
- Never transmit inconsistent local and international phone formats.

Example:

text

```
+27821234567
```

### 5.2 Timestamps

All timestamps must be serialized in ISO-8601 UTC format.

React / TypeScript:

typescript

```
const timestamp = new Date().toISOString();
```

Flutter / Dart:

dart

```
final timestamp = DateTime.now().toUtc().toIso8601String();
```

Never transmit ambiguous local timestamps.

### 5.3 GPS Coordinates

All location payloads must contain numeric coordinates.

json

```
{
  "lat": -26.2041,
  "lng": 28.0473
}
```

Rules:

- Latitude: -90 to 90.
- Longitude: -180 to 180.
- Both values must be numeric.
- Never reverse latitude and longitude.
- PostGIS handles server-side geometry conversion using:

sql

```
ST_MakePoint(lng, lat)
```

### 5.4 Location Ping Payload

The mobile application should maintain a consistent location ping structure.

json

```
{
  "incidentId": "incident-id",
  "sequenceNum": 1,
  "lat": -26.2041,
  "lng": 28.0473,
  "accuracy": 8.5,
  "speed": 1.2,
  "heading": 180,
  "battery": 85,
  "timestamp": "2026-12-13T18:00:00.000Z"
}
```

The backend API contract remains authoritative for required and optional fields.

---

## 6\. Emergency Safety & UX Rules

These requirements are mandatory because the application handles emergency incidents.

### 6.1 Subscription & Entitlement Validation

Never trust local UI state to determine whether a user is entitled to trigger an incident or use Test SOS.

The backend is the source of truth.

Both applications must handle these API errors gracefully:

| Error code | Expected application behaviour |
| --- | --- |
| SUBSCRIPTION\_REQUIRED | Explain that an active subscription is required. |
| TEST\_SOS\_QUOTA\_EXCEEDED | Explain that the available Test SOS quota has been exhausted. |
| NO\_PARTNER\_COVERAGE | Inform the user that partner coverage is unavailable. |
| ROSTER\_INACTIVE | Explain that the user's organisation roster access is inactive. |

Never bypass backend entitlement checks by modifying client-side state.

### 6.2 Offline & Flaky Network Resilience — Khuliso

The mobile application must:

1. Detect WebSocket disconnections.
2. Buffer location.ping messages locally.
3. Preserve their original sequenceNum values.
4. Reconnect automatically when connectivity returns.
5. Flush queued messages sequentially.
6. Handle duplicate or delayed acknowledgements safely.
7. Avoid silently losing queued location updates.
8. Clearly communicate connectivity problems to the user.

SMS fallback must only be implemented where the backend and supported emergency workflow explicitly provide it.

The application must never falsely indicate that an SOS has been successfully received when transmission has failed.

### 6.3 Escalation Visibility — Idah

The web application must ensure:

1. ESCALATED\_NO\_RESPONSE incidents immediately appear at the top of the operator queue.
2. Escalated incidents remain visually distinct.
3. The 25-second escalation countdown is visible.
4. Operators receive clear audio/visual urgency notifications.
5. New incident updates are reflected in real time.
6. GPS breadcrumb updates appear without requiring a manual refresh.
7. Operators can distinguish active, escalated, resolved, and false-alarm incidents.

Audio notifications must respect browser permissions and operator notification settings.

### 6.4 False Alarm Verification

False-alarm verification must use the backend-defined verification process.

Supported verification fields include:

- national\_id\_last4
- Duress PIN

Never expose complete national ID numbers or sensitive authentication information in logs, browser storage, or application analytics.

A duress PIN must never be treated as ordinary authentication data or exposed to other users.

---

## 7\. API & WebSocket Integration Standards

Both applications must consume the same backend API contracts.

### REST API

Base path:

text

```
/api/v1
```

Core incident operations include:

text

```
GET    /api/v1/incidents
POST   /api/v1/incidents
POST   /api/v1/incidents/{id}/confirm-dispatch
POST   /api/v1/incidents/{id}/false-alarm
```

The backend team must define and document the authoritative request and response schemas.

### WebSocket

Connection URL:

text

```
${WS_URL}
```

The WebSocket service must support the backend-defined event contracts for:

- Incident creation.
- Incident status updates.
- GPS location.ping updates.
- Partner assignment.
- Dispatch confirmation.
- Escalation notifications.
- Incident resolution.

Both applications must handle:

- Reconnection.
- Authentication expiration.
- Connection failures.
- Duplicate events.
- Out-of-order updates.
- Invalid payloads.

---

## 8\. Testing & Quality Assurance

### Khuliso — Mobile Testing

Before submitting a pull request, Khuliso must test:

- SOS trigger functionality.
- Test SOS quota handling.
- GPS permissions.
- Location tracking.
- WebSocket reconnection.
- Offline location buffering.
- Sequential location delivery.
- False-alarm verification.
- API error handling.
- Android and iOS compatibility.

### Idah — Web Testing

Before submitting a pull request, Idah must test:

- Incident queue loading.
- Incident prioritisation.
- Escalated incident visibility.
- Live GPS map updates.
- WebSocket reconnection.
- 25-second escalation countdown.
- Operator verification.
- False-alarm handling.
- Tenant roster management.
- Audit log access.
- API error handling.
- Production build.

### Shared Quality Requirements

Every pull request must:

- Have a clear description.
- Include the relevant feature or bug reference.
- Pass applicable linting checks.
- Pass applicable tests.
- Avoid committing environment secrets.
- Avoid modifying unrelated application workspaces.
- Be reviewed before merging.

---

## 9\. Final Developer Assignment Summary

| Responsibility | Khuliso | Idah |
| --- | --- | --- |
| Application | Mobile | Web |
| Framework | Flutter / Dart | React / TypeScript |
| Directory | `apps/mobile/` | `apps/web/` |
| SOS trigger UI | Yes | No |
| GPS collection | Yes | No |
| Offline GPS buffering | Yes | No |
| Mobile calling integration | Yes | No |
| Call Center console | No | Yes |
| Live tactical map | No | Yes |
| Incident operator queue | No | Yes |
| Escalation dashboard | No | Yes |
| Tenant Admin Portal | No | Yes |
| Audit Log interface | No | Yes |
| REST API integration | Yes | Yes |
| WebSocket integration | Yes | Yes |
| Backend modifications | Coordination required | Coordination required |

## 10\. Non-Negotiable Project Rule

**Khuliso owns the mobile application. Idah owns the web application. The backend remains a shared integration point managed by the backend team.**

Neither developer should overwrite, restructure, or modify another developer's assigned workspace without prior coordination.

All work must be developed through feature branches, reviewed through pull requests, and merged into `develop` only after approval.

The goal is to maintain independent development, consistent API integration, reliable emergency functionality, and a production-ready Reskueme platform.