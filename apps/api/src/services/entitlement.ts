import { pool } from "../db/pool";

export type IncidentType = "LIVE_SOS" | "TEST_SOS";
export type CallMode = "DIRECT_PHONE" | "IN_APP_VOIP";

export interface EntitlementResult {
  allowed: boolean;
  code?: string;
  reason?: string;
  user?: {
    id: string;
    tenantId: string;
    userType: string;
    rosterStatus: string;
    lastTestSosAt: string | null;
  };
}

function isSameUtcMonth(a: Date, b: Date): boolean {
  return (
    a.getUTCFullYear() === b.getUTCFullYear() &&
    a.getUTCMonth() === b.getUTCMonth()
  );
}

export async function checkIncidentEntitlement(params: {
  userId: string;
  incidentType: IncidentType;
  callMode?: CallMode;
  hasPartnerCoverage: boolean;
}): Promise<EntitlementResult> {
  const { userId, incidentType, callMode, hasPartnerCoverage } = params;

  const userRes = await pool.query<{
    id: string;
    tenant_id: string;
    user_type: string;
    roster_status: string;
    last_test_sos_at: string | null;
  }>(
    `
    SELECT id, tenant_id, user_type, roster_status, last_test_sos_at
    FROM users
    WHERE id = $1
    `,
    [userId]
  );

  const user = userRes.rows[0];
  if (!user) {
    return { allowed: false, code: "USER_NOT_FOUND", reason: "User not found" };
  }

  if (user.roster_status !== "ACTIVE") {
    return {
      allowed: false,
      code: "ROSTER_INACTIVE",
      reason: "User account/roster status is not active",
    };
  }

  // Check active subscription (user-level for B2C or tenant-level for B2B)
  const subRes = await pool.query<{ id: string }>(
    `
    SELECT id
    FROM subscriptions
    WHERE status = 'ACTIVE'
      AND current_period_start <= NOW()
      AND current_period_end >= NOW()
      AND (
        (user_id = $1)
        OR (user_id IS NULL AND tenant_id = $2)
      )
    LIMIT 1
    `,
    [user.id, user.tenant_id]
  );

  const hasActiveSubscription = subRes.rows.length > 0;

  if (incidentType === "LIVE_SOS") {
    if (!hasActiveSubscription) {
      return {
        allowed: false,
        code: "SUBSCRIPTION_REQUIRED",
        reason: "Active subscription or B2B corporate entitlement required for Live SOS",
      };
    }

    return {
      allowed: true,
      user: {
        id: user.id,
        tenantId: user.tenant_id,
        userType: user.user_type,
        rosterStatus: user.roster_status,
        lastTestSosAt: user.last_test_sos_at,
      },
    };
  }

  // TEST_SOS flow (primarily for unsubscribed B2C users, or testing)
  if (user.user_type === "B2C_INDIVIDUAL" && !hasActiveSubscription) {
    if (!hasPartnerCoverage) {
      return {
        allowed: false,
        code: "NO_PARTNER_COVERAGE",
        reason: "Test SOS requires an active Armed Response partner covering your location",
      };
    }

    if (callMode && callMode !== "IN_APP_VOIP") {
      return {
        allowed: false,
        code: "TEST_SOS_VOIP_ONLY",
        reason: "Test SOS for unsubscribed B2C users is allowed via In-App VoIP only",
      };
    }

    if (user.last_test_sos_at) {
      const lastDate = new Date(user.last_test_sos_at);
      if (isSameUtcMonth(lastDate, new Date())) {
        return {
          allowed: false,
          code: "TEST_SOS_QUOTA_EXCEEDED",
          reason: "Monthly Test SOS quota (1 per month) already used",
        };
      }
    }
  }

  return {
    allowed: true,
    user: {
      id: user.id,
      tenantId: user.tenant_id,
      userType: user.user_type,
      rosterStatus: user.roster_status,
      lastTestSosAt: user.last_test_sos_at,
    },
  };
}