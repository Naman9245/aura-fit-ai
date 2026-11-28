-- Your own routine.
--
-- * profiles.routine: the person's changes to Josh's plan, as JSON text:
--   {"basis": "gym-6-intermediate", "workouts": {"legs": [{"id":
--   "back_squat", "sets": 4}, ...]}}. Only the workouts they changed are
--   in it, and only while the plan it was made for (basis) is the one they
--   have. It syncs with the rest of the profile, so it's on every phone.

alter table public.profiles
  add column routine text
    check (char_length(routine) <= 20000);

comment on column public.profiles.routine is
  'The person''s own changes to the plan''s workouts, as JSON text.';
