-- "Boiled Egg / Omelette Bread Toast" is a bread omelette: two eggs made
-- into an omelette with two slices of bread, 394 kcal. Its name led people
-- to it when they meant a boiled egg (78 kcal). It's now named for what it
-- is, found as a bread omelette or egg toast, and counted by itself.
--
-- The update takes the next number from foods_seq (foods_stamp), so phones
-- fetch it with their next catalogue sync. app/assets/foods.json carries the
-- same row and number, from LATER_FIXES in app/tool/build_food_catalogue.py.
-- The number comes right after the highest one given out so far.
select setval('public.foods_seq', (select max(seq) from public.foods));

update public.foods
set name = 'Bread Omelette (2 Eggs, 2 Slices)',
    aliases = ARRAY['bread omelette', 'bread omlet', 'anda bread', 'bread anda', 'egg toast', 'omelette toast']::text[],
    portions = '[{"unit":"bread omelette","grams":170}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000133';
