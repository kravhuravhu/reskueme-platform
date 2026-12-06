# ReskueMe Platform — AI & Engineering Context (NKS Capital)

## 1. Platform Overview
- **Product:** ReskueMe — Multi-tenant emergency response platform supplied by **NKS Capital (Pty) Ltd**.
- **Cloud Host:** **Oxide Cloud Services (OCS)** (Data Sciences Corporation) using **Virtuozzo** container environments.
- **Tech Stack:**
  - Mobile (`apps/mobile`): **Flutter / Dart** (iOS & Android)
  - Web (`apps/web`): **React + TypeScript + Mapbox** (Call Center "Pages", Client Admin Portal, Platform Admin)
  - API (`apps/api`): **Node.js + TypeScript** (REST API, WebSocket broker, PostGIS matcher, telephony/VoIP + SMS fallback adapter, escalation timer)
  - Database (`infra/db`): **PostgreSQL 16 + PostGIS** + **Redis** + **OCS S3 Object Storage**

## 2. User Types, Onboarding & Entitlement Rules
- **B2B Corporate Employees:**
  - Do NOT self-register and do NOT pay directly.
  - Provisioned via company-supplied employee roster; authenticate via **Organization / Institution Sign-In** (OIDC / SAML 2.0, e.g., Microsoft Entra ID).
  - Active SOS access is funded by the corporate client and requires both an `ACTIVE` roster entry and an `ACTIVE` tenant subscription.
- **B2C Individual Users:**
  - Register for free (Email/Phone + OTP).
  - When unsubscribed (`UNSUBSCRIBED` or `EXPIRED`), the main SOS trigger button is **blurred/locked** on the UI and blocked (`HTTP 403`) on the backend for live SOS.
  - **Monthly Test SOS Rule:** Unsubscribed B2C users may use a **1-time-per-month Test SOS** ONLY if PostGIS confirms an active Armed Response partner covers their location AND ONLY via **In-App VoIP** (`IN_APP_VOIP`)—never direct PSTN phone call.
  - When a personal subscription activates via webhook, the SOS button unblurs immediately without app restart.
- **Armed Response Partners (Prototype v1.0):**
  - No partner UI/app in v1.0. PostGIS matches the user's live coordinates to the nearest active coverage polygon; the Call Center operator calls the partner's control room externally while guiding them with live tracking.

## 3. Incident Lifecycle & Call Center Scenarios (1–3)
- **Valid Incident Statuses:**
  `PENDING_VERIFICATION`, `DISPATCH_CONFIRMED`, `ESCALATED_NO_RESPONSE`, `FALSE_ALARM`, `PARTNER_ASSIGNED`, `UNIT_EN_ROUTE`, `UNIT_ON_SCENE`, `RESOLVED`
- **Hybrid Call Modes:** `DIRECT_PHONE` (PSTN/cellular) or `IN_APP_VOIP` (WebRTC/SIP).
- **Scenario 1 ("YES" — In Trouble):** Confirm emergency -> match nearest Armed Response partner via PostGIS -> dispatch & track unit status/ETA.
- **Scenario 2 ("NO" — Safe / Mistake):** Mandatory identity/duress verification (Name + ID last-4 or Security PIN) -> mark `FALSE_ALARM` -> close incident & stop live GPS tracking.
- **Scenario 3 (No Answer / Call Drops):** Server-side timeout (default `25s`) or failed/unanswered call webhook -> auto-escalate to `ESCALATED_NO_RESPONSE` and dispatch nearest Armed Response unit to live/last known location.

## 4. Telemetry, SMS Fallback & Formatting Standards
- **Live Moving GPS:** Stream `location.ping` every `3–5s` (or `~5m` movement) while incident is active; stop immediately upon `RESOLVED` or `FALSE_ALARM`.
- **Offline / Data Failure SMS Fallback:** If `POST /api/v1/incidents` gets no `HTTP 201` within `5s`, send compact SMS:
  `NKS_SOS|v1|<user_id>|<short_token>|<lat>|<lng>|<accuracy_m>|<unix_epoch_sec>`
- **Standards:** All timestamps in **ISO-8601 UTC**; all phone numbers in **E.164** (`+27...`); all DB queries scoped by `tenant_id` where applicable.