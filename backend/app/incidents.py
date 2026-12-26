# Find a 30-minute window (event time) with enough different "down" reporters.
OPEN = """
INSERT INTO incidents (houma, service, started_at)
SELECT houma, service, min(r.at)
FROM reports last JOIN reports r USING (houma, service)
WHERE houma = %(houma)s AND service = %(service)s AND NOT last.up AND NOT r.up
    AND last.at >= %(at)s AND r.at BETWEEN last.at - interval '30 minutes' AND last.at
    AND r.at > (SELECT coalesce(max(ended_at), '-infinity') FROM incidents
                WHERE houma = %(houma)s AND service = %(service)s)  -- older ones cannot reopen it
GROUP BY houma, service, last.id
HAVING count(DISTINCT r.reporter) >= %(quorum)s
ORDER BY min(r.at) LIMIT 1
ON CONFLICT DO NOTHING  -- the one_open_incident index refuses a second open incident"""

# End at the first "up" of the second reporter. NULL (still open) if there is none.
CLOSE = """
UPDATE incidents i SET ended_at = (
    SELECT min(at) FROM reports r
    WHERE r.houma = i.houma AND r.service = i.service AND up AND at > i.started_at
    GROUP BY reporter ORDER BY min(at) OFFSET 1 LIMIT 1)
WHERE houma = %(houma)s AND service = %(service)s AND ended_at IS NULL
RETURNING ended_at"""

STATUS = """
SELECT *, greatest(0, 1 - downtime_minutes / 432) AS budget_remaining FROM (  -- 432 = 30 days / 100
SELECT houma, service,
    CASE WHEN bool_or(ended_at IS NULL AND id IS NOT NULL) THEN 'down' ELSE 'up' END AS state,
    coalesce(sum(extract(epoch FROM greatest(interval '0', coalesce(ended_at, now())
        - greatest(started_at, now() - interval '30 days'))) / 60)
        FILTER (WHERE id IS NOT NULL), 0)::float AS downtime_minutes,
    (avg(extract(epoch FROM ended_at - started_at)) / 60)::float AS mttr_minutes
FROM unnest(%s::text[]) AS houma CROSS JOIN unnest(%s::text[]) AS service
LEFT JOIN incidents USING (houma, service)  -- keeps those without any incident
GROUP BY houma, service) AS totals ORDER BY houma, service"""
