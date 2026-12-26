-- FICTIONAL demo data: these outages never happened.
-- Safe to run more than once: only demo rows are replaced.
BEGIN;

DELETE FROM incidents WHERE demo;

INSERT INTO incidents (houma, service, started_at, ended_at, demo)
SELECT houma, service, now() - age, now() - age + duration, true
FROM (VALUES
    -- charguia water: 500 minutes down, the whole 432-minute budget is spent
    ('charguia',  'water',    interval '20 days', interval '300 minutes'),
    ('charguia',  'water',    interval '6 days',  interval '200 minutes'),
    -- ben-arous power: 324 minutes down, 25% of the budget left
    ('ben-arous', 'power',    interval '12 days', interval '324 minutes'),
    -- le-bardo internet: 216 minutes down, 50% left
    ('le-bardo',  'internet', interval '15 days', interval '120 minutes'),
    ('le-bardo',  'internet', interval '3 days',  interval '96 minutes'),
    -- ariana water: 108 minutes down, 75% left
    ('ariana',    'water',    interval '9 days',  interval '108 minutes'),
    -- la-marsa power: older than 30 days, counts in MTTR but not in the budget
    ('la-marsa',  'power',    interval '40 days', interval '90 minutes')
) AS demo_incidents (houma, service, age, duration);

COMMIT;
