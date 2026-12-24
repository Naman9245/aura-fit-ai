-- Weekend flex.
--
-- * goals.weekday_cut_kcal: the kcal that come off the day's target from
--   Monday to Friday, for Sunday to get back. Null while it's off, and 0
--   when it's on without any room above the safe minimum. Turning it on or
--   off starts a new goal with the same numbers, so past days keep the
--   target they had. No day may go under the lowest floor, whatever a bug
--   sends.

alter table public.goals
  add column weekday_cut_kcal integer
    check (weekday_cut_kcal between 0 and 100),
  add constraint goals_weekday_floor
    check (calories_kcal - weekday_cut_kcal >= 1200);

comment on column public.goals.weekday_cut_kcal is
  'Weekend flex: kcal off each day, Monday to Friday, for Sunday. Null: off.';
