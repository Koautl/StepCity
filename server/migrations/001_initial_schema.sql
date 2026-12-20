BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE app_users (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    created_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'deleted'))
);

CREATE TABLE profiles (
    user_id uuid PRIMARY KEY REFERENCES app_users(id) ON DELETE CASCADE,
    display_name text NOT NULL CHECK (char_length(display_name) BETWEEN 1 AND 32),
    friend_code text NOT NULL UNIQUE,
    time_zone text NOT NULL DEFAULT 'UTC',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE wallets (
    user_id uuid NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    currency text NOT NULL CHECK (currency IN ('coins', 'strides', 'gems')),
    balance bigint NOT NULL DEFAULT 0 CHECK (balance >= 0),
    version bigint NOT NULL DEFAULT 0,
    updated_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, currency)
);

CREATE TABLE currency_ledger (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id uuid NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    currency text NOT NULL CHECK (currency IN ('coins', 'strides', 'gems')),
    delta bigint NOT NULL CHECK (delta <> 0),
    reason text NOT NULL,
    reference_id text,
    idempotency_key uuid NOT NULL,
    balance_after bigint NOT NULL CHECK (balance_after >= 0),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (user_id, idempotency_key)
);

CREATE INDEX currency_ledger_user_created_idx
    ON currency_ledger (user_id, created_at DESC);

CREATE TABLE step_days (
    user_id uuid NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    day_key date NOT NULL,
    time_zone text NOT NULL,
    reported_steps integer NOT NULL DEFAULT 0 CHECK (reported_steps >= 0),
    credited_steps integer NOT NULL DEFAULT 0 CHECK (credited_steps BETWEEN 0 AND 20000),
    strides_credited integer NOT NULL DEFAULT 0 CHECK (strides_credited BETWEEN 0 AND 95),
    curve_version integer NOT NULL DEFAULT 1,
    first_sync_at timestamptz NOT NULL DEFAULT now(),
    last_sync_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, day_key)
);

CREATE TABLE step_sync_requests (
    user_id uuid NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    idempotency_key uuid NOT NULL,
    response jsonb NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, idempotency_key)
);

CREATE TABLE cities (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id uuid NOT NULL UNIQUE REFERENCES app_users(id) ON DELETE CASCADE,
    name text NOT NULL DEFAULT 'StepCity' CHECK (char_length(name) BETWEEN 1 AND 40),
    city_xp integer NOT NULL DEFAULT 0 CHECK (city_xp >= 0),
    save_version bigint NOT NULL DEFAULT 0,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE building_instances (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    city_id uuid NOT NULL REFERENCES cities(id) ON DELETE CASCADE,
    catalog_id text NOT NULL,
    grid_x smallint NOT NULL CHECK (grid_x >= 0),
    grid_y smallint NOT NULL CHECK (grid_y >= 0),
    rotation smallint NOT NULL DEFAULT 0 CHECK (rotation BETWEEN 0 AND 3),
    level smallint NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 100),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX building_instances_city_idx ON building_instances (city_id);

CREATE TABLE friendships (
    requester_id uuid NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    addressee_id uuid NOT NULL REFERENCES app_users(id) ON DELETE CASCADE,
    status text NOT NULL CHECK (status IN ('pending', 'accepted', 'blocked')),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (requester_id, addressee_id),
    CHECK (requester_id <> addressee_id)
);

CREATE TABLE city_snapshots (
    city_id uuid NOT NULL REFERENCES cities(id) ON DELETE CASCADE,
    snapshot_version bigint NOT NULL,
    payload jsonb NOT NULL,
    published_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (city_id, snapshot_version)
);

CREATE OR REPLACE FUNCTION step_reward(step_total integer)
RETURNS integer
LANGUAGE sql
IMMUTABLE
STRICT
AS $$
    SELECT
        LEAST(GREATEST(step_total, 0), 5000) / 100
        + LEAST(GREATEST(step_total - 5000, 0), 5000) / 200
        + LEAST(GREATEST(step_total - 10000, 0), 10000) / 500;
$$;

CREATE OR REPLACE FUNCTION sync_daily_steps(
    p_user_id uuid,
    p_day_key date,
    p_time_zone text,
    p_reported_steps integer,
    p_idempotency_key uuid
)
RETURNS TABLE (
    new_credit integer,
    credited_steps integer,
    balance bigint,
    replayed boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    prior_response jsonb;
    previous_total integer;
    accepted_total integer;
    calculated_credit integer;
    updated_balance bigint;
    response_payload jsonb;
BEGIN
    IF p_reported_steps < 0 THEN
        RAISE EXCEPTION 'reported steps must be nonnegative' USING ERRCODE = '22023';
    END IF;
    IF char_length(p_time_zone) NOT BETWEEN 1 AND 64 THEN
        RAISE EXCEPTION 'invalid time zone' USING ERRCODE = '22023';
    END IF;

    SELECT response INTO prior_response
    FROM step_sync_requests
    WHERE user_id = p_user_id AND idempotency_key = p_idempotency_key;

    IF prior_response IS NOT NULL THEN
        RETURN QUERY SELECT
            (prior_response->>'new_credit')::integer,
            (prior_response->>'credited_steps')::integer,
            (prior_response->>'balance')::bigint,
            true;
        RETURN;
    END IF;

    INSERT INTO step_days (user_id, day_key, time_zone)
    VALUES (p_user_id, p_day_key, p_time_zone)
    ON CONFLICT (user_id, day_key) DO NOTHING;

    SELECT sd.credited_steps INTO previous_total
    FROM step_days sd
    WHERE sd.user_id = p_user_id AND sd.day_key = p_day_key
    FOR UPDATE;

    accepted_total := GREATEST(previous_total, LEAST(p_reported_steps, 20000));
    calculated_credit := GREATEST(0, step_reward(accepted_total) - step_reward(previous_total));

    UPDATE step_days
    SET reported_steps = GREATEST(step_days.reported_steps, p_reported_steps),
        credited_steps = accepted_total,
        strides_credited = strides_credited + calculated_credit,
        last_sync_at = now()
    WHERE user_id = p_user_id AND day_key = p_day_key;

    INSERT INTO wallets (user_id, currency, balance)
    VALUES (p_user_id, 'strides', 0)
    ON CONFLICT (user_id, currency) DO NOTHING;

    UPDATE wallets
    SET balance = wallets.balance + calculated_credit,
        version = wallets.version + 1,
        updated_at = now()
    WHERE user_id = p_user_id AND currency = 'strides'
    RETURNING wallets.balance INTO updated_balance;

    IF calculated_credit > 0 THEN
        INSERT INTO currency_ledger (
            user_id, currency, delta, reason, reference_id,
            idempotency_key, balance_after
        ) VALUES (
            p_user_id, 'strides', calculated_credit, 'daily_steps',
            p_day_key::text, p_idempotency_key, updated_balance
        );
    END IF;

    response_payload := jsonb_build_object(
        'new_credit', calculated_credit,
        'credited_steps', accepted_total,
        'balance', updated_balance
    );
    INSERT INTO step_sync_requests (user_id, idempotency_key, response)
    VALUES (p_user_id, p_idempotency_key, response_payload);

    RETURN QUERY SELECT calculated_credit, accepted_total, updated_balance, false;
END;
$$;

REVOKE ALL ON FUNCTION sync_daily_steps(uuid, date, text, integer, uuid) FROM PUBLIC;

COMMIT;

