BEGIN;

-- 1. Ensure PostGIS & pgcrypto are active
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 2. Seed B2C Pool Tenant & a B2B Corporate Tenant
INSERT INTO tenants (id, name, tenant_type, country_code)
VALUES
  ('00000000-0000-0000-0000-000000000001', 'ReskueMe Individual Pool (B2C)', 'B2C_POOL', 'ZA'),
  ('00000000-0000-0000-0000-000000000002', 'NKS Capital Corporate (B2B)', 'B2B_CORPORATE', 'ZA')
ON CONFLICT (id) DO NOTHING;

-- 3. Seed Armed Response Partner & PostGIS Coverage Polygon
-- Polygon covers lat [-26.1700, -26.0800], lng [28.1800, 28.2900]
-- Test point (-26.125, 28.235) sits squarely inside this zone.
INSERT INTO response_partners (id, name, control_room_phone_e164, status)
VALUES
  ('11111111-1111-1111-1111-111111111111', 'Demo Armed Response Control Room', '+27110009911', 'ACTIVE')
ON CONFLICT (id) DO NOTHING;

INSERT INTO partner_coverage_zones (id, partner_id, zone_name, priority_rank, boundary)
VALUES (
  '22222222-2222-2222-2222-222222222222',
  '11111111-1111-1111-1111-111111111111',
  'Primary Test Sector',
  1,
  ST_GeogFromText('POLYGON((28.1800 -26.1700, 28.2900 -26.1700, 28.2900 -26.0800, 28.1800 -26.0800, 28.1800 -26.1700))')
)
ON CONFLICT (id) DO NOTHING;

-- 4. Seed Test Users & Active Subscription for Subscribed User
-- Fixed UUIDs so your curl tests are repeatable:
--   Unsubscribed B2C user : aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1
--   Subscribed B2C user   : aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2
DO $$
DECLARE
  v_user_type_col text;
  v_status_col text;
  v_sub_start_col text;
  v_sub_end_col text;
  v_has_sub_user_id boolean;
BEGIN
  SELECT column_name INTO v_user_type_col
  FROM information_schema.columns
  WHERE table_name = 'users' AND column_name IN ('user_type', 'account_type', 'role')
  LIMIT 1;

  SELECT column_name INTO v_status_col
  FROM information_schema.columns
  WHERE table_name = 'users' AND column_name IN ('roster_status', 'status')
  LIMIT 1;

  -- Insert unsubscribed B2C user (aaaaaaa1)
  IF v_user_type_col IS NOT NULL AND v_status_col IS NOT NULL THEN
    EXECUTE format(
      'INSERT INTO users (id, tenant_id, %I, %I)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (id) DO NOTHING',
      v_user_type_col, v_status_col
    )
    USING 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
          '00000000-0000-0000-0000-000000000001',
          'B2C_INDIVIDUAL',
          'ACTIVE';

    -- Insert subscribed B2C user (aaaaaaa2)
    EXECUTE format(
      'INSERT INTO users (id, tenant_id, %I, %I)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (id) DO NOTHING',
      v_user_type_col, v_status_col
    )
    USING 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
          '00000000-0000-0000-0000-000000000001',
          'B2C_INDIVIDUAL',
          'ACTIVE';
  ELSE
    RAISE NOTICE 'Inspect `\\d users` to insert test users if column names differ.';
  END IF;

  -- Seed an active subscription for aaaaaaa2 if subscriptions table exists
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'subscriptions') THEN
    SELECT column_name INTO v_sub_start_col
    FROM information_schema.columns
    WHERE table_name = 'subscriptions' AND column_name IN ('current_period_start', 'starts_at', 'start_date')
    LIMIT 1;

    SELECT column_name INTO v_sub_end_col
    FROM information_schema.columns
    WHERE table_name = 'subscriptions' AND column_name IN ('current_period_end', 'ends_at', 'end_date')
    LIMIT 1;

    SELECT EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_name = 'subscriptions' AND column_name = 'user_id'
    ) INTO v_has_sub_user_id;

    IF v_sub_start_col IS NOT NULL AND v_sub_end_col IS NOT NULL AND v_has_sub_user_id THEN
      EXECUTE format(
        'INSERT INTO subscriptions (id, tenant_id, user_id, status, %I, %I)
         VALUES ($1, $2, $3, $4, NOW() - INTERVAL ''1 day'', NOW() + INTERVAL ''30 days'')
         ON CONFLICT (id) DO NOTHING',
        v_sub_start_col, v_sub_end_col
      )
      USING 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
            '00000000-0000-0000-0000-000000000001',
            'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
            'ACTIVE';
    ELSE
      RAISE NOTICE 'Inspect `\\d subscriptions` to insert active subscription if column names differ.';
    END IF;
  END IF;
END $$;

COMMIT;