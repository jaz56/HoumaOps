-- Safe to run more than once.
CREATE TABLE IF NOT EXISTS reports (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    houma text NOT NULL,
    service text NOT NULL,
    up boolean NOT NULL,
    reporter uuid NOT NULL,
    at timestamptz NOT NULL
);

CREATE INDEX IF NOT EXISTS reports_lookup ON reports (houma, service, at);

CREATE TABLE IF NOT EXISTS incidents (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    houma text NOT NULL,
    service text NOT NULL,
    started_at timestamptz NOT NULL,
    ended_at timestamptz CHECK (ended_at >= started_at),
    demo boolean NOT NULL DEFAULT false
);

-- Second safety net behind the advisory lock: one open incident at most.
CREATE UNIQUE INDEX IF NOT EXISTS one_open_incident
    ON incidents (houma, service) WHERE ended_at IS NULL;
