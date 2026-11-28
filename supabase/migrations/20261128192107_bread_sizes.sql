-- Breads counted by the bread, in sizes.
--
-- * Rotis, parathas, puris, bhaturas, naans, kulchas, uttapam, puran poli
--   and thalipeeth are counted by the bread ("2 parathas", not "2 pieces"),
--   in a small, medium or large size. Medium is the old piece, and comes
--   first, as the size the logger starts on.
-- * Plain paratha drops "Triangle" from its name: it's made square too.
-- * Samosa, kachori, vada pav, tikki, gulab jamun and other snacks and
--   sweets are counted by their own name instead of "piece".
--
-- Every update takes the next number from foods_seq (foods_stamp), so
-- phones fetch these with their next catalogue sync. app/assets/foods.json
-- carries the same rows and numbers, from LATER_FIXES in
-- app/tool/build_food_catalogue.py. The numbers start right after the
-- highest one given out so far.
select setval('public.foods_seq', (select max(seq) from public.foods));

update public.foods set portions = '[{"unit":"medium roti","grams":40},{"unit":"small roti","grams":30},{"unit":"large roti","grams":50}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000079';
update public.foods set portions = '[{"unit":"medium chapati","grams":44},{"unit":"small chapati","grams":34},{"unit":"large chapati","grams":55}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000007a';
update public.foods set portions = '[{"unit":"medium roti","grams":65},{"unit":"small roti","grams":50},{"unit":"large roti","grams":80}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000007b';
update public.foods set portions = '[{"unit":"medium roti","grams":70},{"unit":"small roti","grams":55},{"unit":"large roti","grams":85}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000007c';
update public.foods set portions = '[{"unit":"medium roti","grams":65},{"unit":"small roti","grams":45},{"unit":"large roti","grams":90}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000007d';
update public.foods set portions = '[{"unit":"medium roti","grams":60},{"unit":"small roti","grams":45},{"unit":"large roti","grams":80}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000007e';
update public.foods set portions = '[{"unit":"medium roti","grams":65},{"unit":"small roti","grams":50},{"unit":"large roti","grams":85}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000007f';
update public.foods set portions = '[{"unit":"medium roti","grams":60},{"unit":"small roti","grams":45},{"unit":"large roti","grams":80}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000080';
update public.foods set portions = '[{"unit":"medium roti","grams":65},{"unit":"small roti","grams":50},{"unit":"large roti","grams":85}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000081';
update public.foods set portions = '[{"unit":"medium roti","grams":55},{"unit":"small roti","grams":45},{"unit":"large roti","grams":75}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000082';
update public.foods set portions = '[{"unit":"medium roti","grams":42},{"unit":"small roti","grams":32},{"unit":"large roti","grams":55}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000083';
update public.foods set name = 'Plain Paratha (Tawa)', aliases = ARRAY['plain paratha', 'sada paratha', 'sada parantha', 'plain parantha', 'tawa paratha', 'square paratha', 'triangle paratha', 'tikona paratha', 'parotta home']::text[], portions = '[{"unit":"medium paratha","grams":60},{"unit":"small paratha","grams":45},{"unit":"large paratha","grams":80}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000084';
update public.foods set portions = '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000085';
update public.foods set portions = '[{"unit":"medium paratha","grams":110},{"unit":"small paratha","grams":80},{"unit":"large paratha","grams":150}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000086';
update public.foods set portions = '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000087';
update public.foods set portions = '[{"unit":"medium paratha","grams":70},{"unit":"small paratha","grams":50},{"unit":"large paratha","grams":95},{"unit":"thepla","grams":45}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000088';
update public.foods set portions = '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000089';
update public.foods set portions = '[{"unit":"medium paratha","grams":95},{"unit":"small paratha","grams":70},{"unit":"large paratha","grams":130}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000008a';
update public.foods set portions = '[{"unit":"medium paratha","grams":95},{"unit":"small paratha","grams":70},{"unit":"large paratha","grams":130}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000008b';
update public.foods set portions = '[{"unit":"medium paratha","grams":115},{"unit":"small paratha","grams":90},{"unit":"large paratha","grams":150}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000008c';
update public.foods set portions = '[{"unit":"medium paratha","grams":80},{"unit":"small paratha","grams":60},{"unit":"large paratha","grams":110}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000008d';
update public.foods set portions = '[{"unit":"medium puri","grams":30},{"unit":"small puri","grams":20},{"unit":"large puri","grams":45}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000008e';
update public.foods set portions = '[{"unit":"medium bhatura","grams":80},{"unit":"small bhatura","grams":60},{"unit":"large bhatura","grams":110}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000008f';
update public.foods set portions = '[{"unit":"medium naan","grams":90},{"unit":"small naan","grams":70},{"unit":"large naan","grams":120}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000090';
update public.foods set portions = '[{"unit":"medium naan","grams":100},{"unit":"small naan","grams":80},{"unit":"large naan","grams":130}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000091';
update public.foods set portions = '[{"unit":"medium kulcha","grams":110},{"unit":"small kulcha","grams":85},{"unit":"large kulcha","grams":140}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000092';
update public.foods set portions = '[{"unit":"medium uttapam","grams":110},{"unit":"small uttapam","grams":80},{"unit":"large uttapam","grams":150}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000111';
update public.foods set portions = '[{"unit":"puri","grams":20},{"unit":"plate","grams":120}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000128';
update public.foods set portions = '[{"unit":"medium samosa","grams":80},{"unit":"small samosa","grams":50},{"unit":"large samosa","grams":110}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000129';
update public.foods set portions = '[{"unit":"bread pakora","grams":95}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000012b';
update public.foods set portions = '[{"unit":"vada pav","grams":115}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000012d';
update public.foods set portions = '[{"unit":"tikki","grams":60}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000130';
update public.foods set portions = '[{"unit":"gulab jamun","grams":45}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000145';
update public.foods set portions = '[{"unit":"medium paratha","grams":70},{"unit":"small paratha","grams":50},{"unit":"large paratha","grams":95}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000197';
update public.foods set portions = '[{"unit":"medium poli","grams":75},{"unit":"small poli","grams":55},{"unit":"large poli","grams":100}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000198';
update public.foods set portions = '[{"unit":"medium thalipeeth","grams":80},{"unit":"small thalipeeth","grams":60},{"unit":"large thalipeeth","grams":110}]'::jsonb
where id = '019a9000-0000-7000-8000-000000000199';
update public.foods set portions = '[{"unit":"medium roti","grams":70},{"unit":"small roti","grams":50},{"unit":"large roti","grams":95}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000019a';
update public.foods set portions = '[{"unit":"kachori","grams":50}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001c4';
update public.foods set portions = '[{"unit":"mathri","grams":15},{"unit":"handful","grams":30}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001c5';
update public.foods set portions = '[{"unit":"khakhra","grams":20}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001c6';
update public.foods set portions = '[{"unit":"dabeli","grams":120}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001ca';
update public.foods set portions = '[{"unit":"vada","grams":60}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001cb';
update public.foods set portions = '[{"unit":"bajji","grams":45}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001cd';
update public.foods set portions = '[{"unit":"jalebi","grams":25},{"unit":"plate (100 g)","grams":100}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001ce';
update public.foods set portions = '[{"unit":"rasgulla","grams":40}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001cf';
update public.foods set portions = '[{"unit":"peda","grams":25}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001d9';
update public.foods set portions = '[{"unit":"medium kulcha","grams":90},{"unit":"small kulcha","grams":70},{"unit":"large kulcha","grams":115}]'::jsonb
where id = '019a9000-0000-7000-8000-0000000001f1';
update public.foods set portions = '[{"unit":"malpua","grams":50}]'::jsonb
where id = '019a9000-0000-7000-8000-00000000020a';
