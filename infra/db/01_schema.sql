-- ============================================================================
-- RESKUEME (NKS CAPITAL) - POSTGRESQL 16 + POSTGIS SCHEMA v1.0
-- ============================================================================
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Tenants (Corporate B2B Organizations + System B2C Pool)
CREATE TABLE tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(160) NOT NULL,
    tenant_type VARCHAR(20) NOT NULL CHECK (tenant_type IN ('B2B_CORPORATE', 'B2C_POOL')),
    country_code CHAR(2) NOT NULL DEFAULT 'ZA',
    sso_issuer_url TEXT,
    sso_client_id VARCHAR(255),
    call_timeout_seconds INT NOT NULL DEFAULT 25,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'SUSPENDED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Users (B2B Employees, B2C Individuals, Call Center Operators, Admins)
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    user_type VARCHAR(20) NOT NULL CHECK (user_type IN ('B2B_EMPLOYEE', 'B2C_INDIVIDUAL', 'OPERATOR', 'ADMIN')),
    full_name VARCHAR(160) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    phone_e164 VARCHAR(25) NOT NULL,
    national_id_encrypted BYTEA,
    national_id_last4 CHAR(4),
    duress_pin_hash TEXT,
    emergency_notes TEXT,
    roster_status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (roster_status IN ('ACTIVE', 'REVOKED')),
    last_test_sos_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_users_tenant ON users(tenant_id);

-- 3. Subscriptions (B2B Tenant Plans & B2C Individual Entitlements)
CREATE TABLE subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    user_id UUID REFERENCES users(id),
    plan_code VARCHAR(50) NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('ACTIVE', 'PAST_DUE', 'CANCELLED', 'EXPIRED')),
    seat_limit INT,
    current_period_start TIMESTAMPTZ NOT NULL,
    current_period_end TIMESTAMPTZ NOT NULL,
    external_billing_ref VARCHAR(120),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Armed Response Partners & Coverage Polygons
CREATE TABLE response_partners (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(160) NOT NULL,
    country_code CHAR(2) NOT NULL DEFAULT 'ZA',
    dispatch_webhook_url TEXT,
    webhook_secret_encrypted BYTEA,
    control_room_phone_e164 VARCHAR(25) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
);

CREATE TABLE partner_coverage_zones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    partner_id UUID NOT NULL REFERENCES response_partners(id),
    zone_name VARCHAR(120) NOT NULL,
    priority_rank INT NOT NULL DEFAULT 1,
    boundary GEOGRAPHY(Polygon, 4326) NOT NULL
);
CREATE INDEX idx_coverage_zones_gist ON partner_coverage_zones USING GIST(boundary);

-- 5. Emergency Incidents (Live SOS & Monthly Test SOS)
CREATE TABLE incidents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    user_id UUID NOT NULL REFERENCES users(id),
    assigned_operator_id UUID REFERENCES users(id),
    incident_type VARCHAR(20) NOT NULL DEFAULT 'LIVE_SOS' CHECK (incident_type IN ('LIVE_SOS', 'TEST_SOS')),
    trigger_channel VARCHAR(20) NOT NULL CHECK (trigger_channel IN ('APP_DATA', 'SMS_FALLBACK')),
    status VARCHAR(30) NOT NULL CHECK (status IN (
        'PENDING_VERIFICATION', 'DISPATCH_CONFIRMED', 'ESCALATED_NO_RESPONSE',
        'FALSE_ALARM', 'PARTNER_ASSIGNED', 'UNIT_EN_ROUTE', 'UNIT_ON_SCENE', 'RESOLVED'
    )),
    call_mode VARCHAR(20) CHECK (call_mode IN ('DIRECT_PHONE', 'IN_APP_VOIP')),
    caller_verified BOOLEAN DEFAULT FALSE,
    disposition_notes TEXT,
    triggered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at TIMESTAMPTZ
);
CREATE INDEX idx_incidents_tenant_status ON incidents(tenant_id, status);

-- 6. Real-Time Moving Location Breadcrumbs
CREATE TABLE incident_locations (
    id BIGSERIAL PRIMARY KEY,
    incident_id UUID NOT NULL REFERENCES incidents(id) ON DELETE CASCADE,
    sequence_num INT NOT NULL,
    coords GEOGRAPHY(Point, 4326) NOT NULL,
    accuracy_meters REAL,
    speed_mps REAL,
    heading_degrees REAL,
    battery_percent SMALLINT,
    captured_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX idx_incident_loc_inc_time ON incident_locations(incident_id, captured_at DESC);

-- 7. Armed Response Dispatches
CREATE TABLE dispatches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    incident_id UUID NOT NULL REFERENCES incidents(id),
    partner_id UUID NOT NULL REFERENCES response_partners(id),
    partner_reference VARCHAR(120),
    status VARCHAR(25) NOT NULL DEFAULT 'ASSIGNED',
    eta_minutes INT,
    unit_callsign VARCHAR(60),
    dispatched_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    on_scene_at TIMESTAMPTZ
);

-- 8. Immutable Compliance & Operational Audit Log
CREATE TABLE audit_logs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id UUID,
    actor_id UUID,
    actor_role VARCHAR(30) NOT NULL,
    action VARCHAR(80) NOT NULL,
    entity_type VARCHAR(50) NOT NULL,
    entity_id VARCHAR(80) NOT NULL,
    metadata JSONB,
    ip_address INET,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);