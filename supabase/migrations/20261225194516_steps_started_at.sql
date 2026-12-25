-- From when a phone counted the steps in a reading, up to measured_at. Two
-- phones carried on the same walk each keep a count of it, and the app needs
-- to know whether counts ran at the same time (the higher one stands for
-- both) or one after the other (they add up). Null for what's typed in, for
-- water, and for readings from before this was kept.
--
-- Goes to the server before any app build that sends it.
alter table public.health_samples
  add column started_at timestamptz;
comment on column public.health_samples.started_at is
  'For steps a phone counted: from when, up to measured_at.';
