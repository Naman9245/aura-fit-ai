-- One Egg, and 348 more Indian dishes.
--
-- * The app has one page for eggs now that asks how they were made and how
--   many there were, so no egg's name says "2 Eggs" any more. The omelette
--   has the numbers that page works out for the same one.
-- * The notes of 43 dishes say plainly whether there's oil in them. The app asks
--   how much oil a dish had only when its note names some, and no longer
--   counts a curry's oil twice.
-- * More of the names people type, each on one food only: "dal" is toor dal,
--   and "bhindi" is bhindi masala rather than raw okra.
-- * 348 foods: every everyday sabzi, and dals, breads, rice, dosas, chicken,
--   mutton, fish, soups, snacks, chutneys, sweets, drinks and fruit. Each
--   dish is worked out from what goes in it: app/tool/dish_recipes.py.
--
-- Every update takes the next number from foods_seq (foods_stamp), and every
-- insert the one after, so phones fetch all of it with their next catalogue
-- sync. app/assets/foods.json carries the same rows and numbers, from
-- MORE_DISHES_FIXES in app/tool/build_food_catalogue.py and from
-- dish_recipes.py. The numbers start right after the highest one given out
-- so far.
select setval('public.foods_seq', (select max(seq) from public.foods));

update public.foods set aliases = ARRAY['samak chawal', 'sama']::text[]
where id = '019a9000-0000-7000-8000-000000000017';
update public.foods set aliases = ARRAY['gai ka doodh', 'cow milk', 'milk', 'doodh']::text[]
where id = '019a9000-0000-7000-8000-00000000002c';
update public.foods set aliases = ARRAY['chaas', 'mattha', 'moru', 'majjige', 'masala chaas', 'neer mor']::text[]
where id = '019a9000-0000-7000-8000-000000000032';
update public.foods set aliases = ARRAY['mutton raw', 'bakra meat']::text[]
where id = '019a9000-0000-7000-8000-000000000038';
update public.foods set aliases = ARRAY['desi ghee', 'cow ghee', 'tup', 'nei', 'ghee']::text[]
where id = '019a9000-0000-7000-8000-00000000003d';
update public.foods set aliases = ARRAY['shakarkand', 'ratalu', 'shakarkandi chaat']::text[]
where id = '019a9000-0000-7000-8000-000000000040';
update public.foods set aliases = ARRAY['pyaaz', 'kanda', 'vengayam', 'onion salad', 'laccha pyaz']::text[]
where id = '019a9000-0000-7000-8000-000000000041';
update public.foods set aliases = '{}'::text[]
where id = '019a9000-0000-7000-8000-000000000047';
update public.foods set aliases = ARRAY['vendhaya keerai']::text[]
where id = '019a9000-0000-7000-8000-000000000048';
update public.foods set aliases = '{}'::text[]
where id = '019a9000-0000-7000-8000-000000000049';
update public.foods set aliases = ARRAY['kobi', 'muttaikose']::text[]
where id = '019a9000-0000-7000-8000-00000000004a';
update public.foods set aliases = ARRAY['vendakkai']::text[]
where id = '019a9000-0000-7000-8000-00000000004c';
update public.foods set aliases = ARRAY['kathirikai', 'ringan']::text[]
where id = '019a9000-0000-7000-8000-00000000004d';
update public.foods set aliases = ARRAY['sorakkai']::text[]
where id = '019a9000-0000-7000-8000-00000000004e';
update public.foods set aliases = ARRAY['dodka', 'peerkangai']::text[]
where id = '019a9000-0000-7000-8000-00000000004f';
update public.foods set aliases = ARRAY['pavakkai', 'karle']::text[]
where id = '019a9000-0000-7000-8000-000000000050';
update public.foods set aliases = ARRAY['haricot beans']::text[]
where id = '019a9000-0000-7000-8000-000000000052';
update public.foods set aliases = ARRAY['khumb']::text[]
where id = '019a9000-0000-7000-8000-000000000053';
update public.foods set aliases = ARRAY['makai', 'bhutta', 'corn', 'roasted corn', 'corn on the cob']::text[]
where id = '019a9000-0000-7000-8000-000000000054';
update public.foods set aliases = ARRAY['mathan']::text[]
where id = '019a9000-0000-7000-8000-000000000055';
update public.foods set aliases = ARRAY['vazhakkai']::text[]
where id = '019a9000-0000-7000-8000-000000000057';
update public.foods set aliases = ARRAY['cheeni', 'shakkar', 'sakkarai', 'sugar']::text[]
where id = '019a9000-0000-7000-8000-000000000075';
update public.foods set aliases = ARRAY['tandoori roti', 'clay oven roti', 'khamiri roti']::text[]
where id = '019a9000-0000-7000-8000-00000000007b';
update public.foods set aliases = ARRAY['plain paratha', 'sada paratha', 'sada parantha', 'plain parantha', 'tawa paratha', 'square paratha', 'triangle paratha', 'tikona paratha', 'parotta home', 'paratha', 'parantha']::text[]
where id = '019a9000-0000-7000-8000-000000000084';
update public.foods set aliases = ARRAY['cauliflower paratha', 'gobi paratha', 'patta gobhi paratha']::text[]
where id = '019a9000-0000-7000-8000-000000000087';
update public.foods set aliases = ARRAY['layered paratha', 'kerala parotta', 'malabar parotta', 'ceylon parotta', 'pudina paratha']::text[], assumption = 'Layered flour dough pan-roasted with 2 tsp ghee or oil'
where id = '019a9000-0000-7000-8000-00000000008d';
update public.foods set aliases = ARRAY['puri', 'atta poori', 'luchi', 'poori']::text[]
where id = '019a9000-0000-7000-8000-00000000008e';
update public.foods set aliases = ARRAY['tandoori naan', 'naan', 'nan']::text[]
where id = '019a9000-0000-7000-8000-000000000090';
update public.foods set aliases = ARRAY['aloo kulcha', 'stuffed kulcha', 'chur chur naan']::text[]
where id = '019a9000-0000-7000-8000-000000000092';
update public.foods set aliases = ARRAY['ubla chawal', 'boiled rice', 'plain rice', 'bhat', 'annam', 'rice', 'chawal', 'white rice', 'steamed rice']::text[]
where id = '019a9000-0000-7000-8000-000000000093';
update public.foods set aliases = ARRAY['cumin rice', 'zeera chawal', 'bagara rice']::text[]
where id = '019a9000-0000-7000-8000-000000000095';
update public.foods set aliases = ARRAY['vegetable pulav', 'tehri', 'pulao', 'veg pulao']::text[]
where id = '019a9000-0000-7000-8000-000000000096';
update public.foods set aliases = ARRAY['nutrela pulao', 'soya tehri', 'meal maker rice', 'soya biryani']::text[]
where id = '019a9000-0000-7000-8000-000000000099';
update public.foods set aliases = ARRAY['dal khichdi', 'kichdi', 'pongal', 'khichdi']::text[]
where id = '019a9000-0000-7000-8000-00000000009a';
update public.foods set aliases = ARRAY['bisibelebath']::text[]
where id = '019a9000-0000-7000-8000-00000000009d';
update public.foods set aliases = ARRAY['hyderabadi chicken biryani', 'murgh biryani', 'hyderabadi biryani', 'lucknowi biryani', 'kolkata biryani', 'dum biryani']::text[], assumption = 'Basmati rice layered with marinated chicken (~35% meat by weight), made with oil and ghee'
where id = '019a9000-0000-7000-8000-0000000000a5';
update public.foods set assumption = 'Basmati rice layered with spiced mutton pieces, made with oil and ghee'
where id = '019a9000-0000-7000-8000-0000000000a6';
update public.foods set aliases = ARRAY['arhar dal', 'yellow dal tadka', 'varan', 'mess dal', 'dal', 'daal', 'dal tadka', 'toor dal']::text[]
where id = '019a9000-0000-7000-8000-0000000000a9';
update public.foods set aliases = ARRAY['moong dal tadka', 'mugachi dal', 'pesara pappu cooked', 'moong dal']::text[]
where id = '019a9000-0000-7000-8000-0000000000ac';
update public.foods set aliases = ARRAY['red lentil dal', 'lal masoor cooked', 'masoor dal']::text[]
where id = '019a9000-0000-7000-8000-0000000000ae';
update public.foods set aliases = ARRAY['bengal gram dal cooked', 'chana dal']::text[]
where id = '019a9000-0000-7000-8000-0000000000b0';
update public.foods set aliases = ARRAY['maa ki dal', 'black urad rajma dal', 'dal bukhara', 'dal maharani']::text[]
where id = '019a9000-0000-7000-8000-0000000000b1';
update public.foods set aliases = ARRAY['panchratna dal', 'mixed lentil dal', 'moong masoor dal']::text[]
where id = '019a9000-0000-7000-8000-0000000000b2';
update public.foods set aliases = ARRAY['tiffin sambar', 'udupi sambar', 'vegetable sambar', 'huli']::text[]
where id = '019a9000-0000-7000-8000-0000000000b4';
update public.foods set aliases = ARRAY['besan kadhi with pakoda', 'kadhi', 'kadhi pakora']::text[], assumption = 'Sour curd-besan gravy with 2 small fried besan pakoras per katori'
where id = '019a9000-0000-7000-8000-0000000000b7';
update public.foods set aliases = ARRAY['rajma curry', 'kidney bean curry', 'rajma']::text[]
where id = '019a9000-0000-7000-8000-0000000000b8';
update public.foods set assumption = '150 g steamed white rice + 150 g home-style rajma masala, made with 1 tsp oil'
where id = '019a9000-0000-7000-8000-0000000000b9';
update public.foods set aliases = ARRAY['dal chawal', 'dal bhat', 'varan bhat', 'dal rice']::text[]
where id = '019a9000-0000-7000-8000-0000000000ba';
update public.foods set assumption = '150 g steamed white rice + 150 g home kadhi, with its oil tempering'
where id = '019a9000-0000-7000-8000-0000000000bb';
update public.foods set assumption = '150 g steamed white rice + 150 g Punjabi chole, made with 1 tsp oil'
where id = '019a9000-0000-7000-8000-0000000000bc';
update public.foods set aliases = ARRAY['black chana sabzi', 'kadala curry', 'ghugni', 'kala chana']::text[]
where id = '019a9000-0000-7000-8000-0000000000be';
update public.foods set assumption = 'Paneer and green peas in home onion-tomato gravy made with oil'
where id = '019a9000-0000-7000-8000-0000000000c6';
update public.foods set assumption = 'Paneer, bell peppers and onion tossed in oil with kadai masala'
where id = '019a9000-0000-7000-8000-0000000000c7';
update public.foods set assumption = 'Paneer cubes marinated in hung curd, spices and a little oil, grilled'
where id = '019a9000-0000-7000-8000-0000000000c9';
update public.foods set assumption = 'Paneer seared in oil, tossed with capsicum, onion and soy-chilli sauce'
where id = '019a9000-0000-7000-8000-0000000000ca';
update public.foods set aliases = ARRAY['potato cauliflower sabzi', 'alu gobi', 'aloo gobhi ki sabzi', 'aloo gobi masala', 'gobi aloo']::text[]
where id = '019a9000-0000-7000-8000-0000000000cf';
update public.foods set aliases = ARRAY['potato peas curry', 'aloo mutter', 'aloo matar ki sabzi']::text[]
where id = '019a9000-0000-7000-8000-0000000000d0';
update public.foods set aliases = ARRAY['cumin potatoes']::text[]
where id = '019a9000-0000-7000-8000-0000000000d1';
update public.foods set assumption = 'Baby potatoes fried, then simmered in spiced curd-tomato gravy'
where id = '019a9000-0000-7000-8000-0000000000d5';
update public.foods set aliases = ARRAY['ladyfinger sabzi', 'vendakkai poriyal', 'bhendi bhaji', 'bhindi ki sabzi', 'bhindi do pyaza', 'okra', 'bhindi', 'bhendi']::text[]
where id = '019a9000-0000-7000-8000-0000000000d6';
update public.foods set aliases = ARRAY['roasted brinjal mash', 'vangyache bharit', 'ringan no olo', 'baingan']::text[]
where id = '019a9000-0000-7000-8000-0000000000d7';
update public.foods set aliases = ARRAY['potato brinjal sabzi', 'baingan ki sabzi']::text[]
where id = '019a9000-0000-7000-8000-0000000000d8';
update public.foods set aliases = ARRAY['ghiya sabzi', 'dudhi bhaji', 'ghiya ki sabzi', 'lauki tamatar', 'lauki', 'ghiya', 'dudhi']::text[]
where id = '019a9000-0000-7000-8000-0000000000d9';
update public.foods set aliases = ARRAY['ridge gourd sabzi', 'dodka bhaji', 'nenua', 'gilki', 'torai', 'tori', 'turai']::text[]
where id = '019a9000-0000-7000-8000-0000000000db';
update public.foods set aliases = ARRAY['apple gourd sabzi']::text[]
where id = '019a9000-0000-7000-8000-0000000000dc';
update public.foods set aliases = ARRAY['karela sabzi', 'pavakkai fry', 'karela']::text[]
where id = '019a9000-0000-7000-8000-0000000000dd';
update public.foods set aliases = ARRAY['band gobhi sabzi', 'cabbage thoran', 'kobi chi bhaji', 'patta gobhi', 'patta gobhi ki sabzi', 'bandh gobhi', 'cabbage sabzi', 'band gobhi']::text[]
where id = '019a9000-0000-7000-8000-0000000000de';
update public.foods set aliases = ARRAY['mixed vegetable dry', 'subz miloni', 'sabzi', 'sabji', 'mix vegetable']::text[]
where id = '019a9000-0000-7000-8000-0000000000df';
update public.foods set aliases = ARRAY['french beans sabzi', 'beans thoran', 'beans', 'farasbi']::text[]
where id = '019a9000-0000-7000-8000-0000000000e0';
update public.foods set aliases = ARRAY['khumb matar', 'mushroom do pyaza', 'mushroom ki sabzi', 'kadai mushroom', 'mushroom', 'matar mushroom']::text[]
where id = '019a9000-0000-7000-8000-0000000000e1';
update public.foods set aliases = ARRAY['rajasthani gatta curry', 'gatte ki kadhi', 'gatte ki sabzi']::text[], assumption = 'Steamed besan dumplings in spiced curd gravy, with 1.5 tsp oil per katori'
where id = '019a9000-0000-7000-8000-0000000000e3';
update public.foods set aliases = ARRAY['gutti vankaya', 'stuffed brinjal', 'bagara baingan', 'bharli vangi']::text[], assumption = 'Baby brinjals in peanut-sesame-coconut masala cooked in oil'
where id = '019a9000-0000-7000-8000-0000000000e5';
update public.foods set aliases = ARRAY['kache kele ki sabzi', 'vazhakkai podimas', 'kacha kela']::text[]
where id = '019a9000-0000-7000-8000-0000000000e9';
update public.foods set name = 'Boiled Egg', aliases = ARRAY['ubla anda', 'hard boiled egg', 'siddha dim', 'boiled whole egg']::text[], assumption = 'Hard-boiled whole chicken egg, peeled'
where id = '019a9000-0000-7000-8000-0000000000eb';
update public.foods set assumption = 'Hard-boiled egg white only, yolk removed'
where id = '019a9000-0000-7000-8000-0000000000ec';
update public.foods set name = 'Masala Omelette', kcal_per_100g = 167.0, protein_g_per_100g = 11.0, carbs_g_per_100g = 3.9, fat_g_per_100g = 11.8, assumption = '2 eggs whisked with onion, tomato, green chilli and coriander, in 1 tsp oil'
where id = '019a9000-0000-7000-8000-0000000000ed';
update public.foods set name = 'Egg White Omelette', assumption = '3 egg whites with vegetables, in 1 tsp oil'
where id = '019a9000-0000-7000-8000-0000000000ee';
update public.foods set name = 'Egg Bhurji', aliases = ARRAY['scrambled indian eggs', 'akuri', 'anda bhurji']::text[], assumption = 'Eggs scrambled with onion, tomato and 1 tsp oil per egg; about 70 g per egg'
where id = '019a9000-0000-7000-8000-0000000000ef';
update public.foods set name = 'Fried Egg', aliases = ARRAY['bullseye egg', 'half fry', 'sunny side up egg']::text[], assumption = '1 egg fried in about 1 tsp oil'
where id = '019a9000-0000-7000-8000-0000000000f0';
update public.foods set name = 'Egg Curry', aliases = ARRAY['muttai kulambu', 'dimer dalna', 'egg masala', 'anda curry', 'anda tari']::text[], assumption = 'Boiled eggs in home onion-tomato gravy with 1 tsp oil per egg; 1 egg with its gravy is about 100 g'
where id = '019a9000-0000-7000-8000-0000000000f1';
update public.foods set assumption = 'Edible tandoori chicken meat marinated in curd, spices and a little oil; a leg piece gives about 110 g'
where id = '019a9000-0000-7000-8000-0000000000f4';
update public.foods set aliases = ARRAY['murgh tikka', 'hariyali chicken tikka', 'hariyali tikka']::text[], assumption = 'Boneless chicken chunks marinated in hung curd and a little oil, skewered and roasted'
where id = '019a9000-0000-7000-8000-0000000000f5';
update public.foods set aliases = ARRAY['tari wala chicken', 'kozhi kulambu', 'murgir jhol', 'chicken curry', 'chicken masala', 'chicken gravy']::text[]
where id = '019a9000-0000-7000-8000-0000000000f6';
update public.foods set aliases = ARRAY['chicken sukha', 'chicken kosha', 'bhuna chicken', 'achari chicken']::text[], assumption = 'Semi-dry chicken tossed in oil with capsicum, onion and roasted spices'
where id = '019a9000-0000-7000-8000-0000000000f7';
update public.foods set assumption = 'Lean minced chicken cooked in oil with green peas and spices'
where id = '019a9000-0000-7000-8000-0000000000fa';
update public.foods set aliases = ARRAY['meen kulambu', 'fish curry', 'kerala fish curry', 'meen curry', 'fish']::text[]
where id = '019a9000-0000-7000-8000-0000000000fc';
update public.foods set aliases = ARRAY['gosht ka salan', 'mutton do pyaza', 'mutton masala', 'mutton', 'gosht']::text[], assumption = 'Bone-out mutton slow-cooked in oil with a spiced onion-curd gravy'
where id = '019a9000-0000-7000-8000-0000000000ff';
update public.foods set assumption = 'Minced chicken kebab grilled on a skewer, brushed with a little oil'
where id = '019a9000-0000-7000-8000-000000000100';
update public.foods set aliases = ARRAY['poha cooked', 'indori poha', 'aval upma', 'aloo poha', 'poha']::text[]
where id = '019a9000-0000-7000-8000-000000000101';
update public.foods set aliases = ARRAY['suji upma', 'uppittu', 'khara bath', 'upma']::text[]
where id = '019a9000-0000-7000-8000-000000000102';
update public.foods set aliases = ARRAY['idli', 'idly', 'thatte idli', 'kanchipuram idli']::text[]
where id = '019a9000-0000-7000-8000-000000000108';
update public.foods set aliases = ARRAY['semolina idli', 'mtr rava idli', 'oats idli']::text[]
where id = '019a9000-0000-7000-8000-000000000109';
update public.foods set aliases = ARRAY['sada dosa', 'dosai', 'dosa', 'plain dosa']::text[]
where id = '019a9000-0000-7000-8000-00000000010b';
update public.foods set aliases = ARRAY['potato dosa']::text[]
where id = '019a9000-0000-7000-8000-00000000010c';
update public.foods set aliases = ARRAY['uthappam', 'ooththappam', 'uttapam']::text[]
where id = '019a9000-0000-7000-8000-000000000111';
update public.foods set aliases = ARRAY['ulundu vadai', 'urad dal vada', 'vada', 'vadai']::text[]
where id = '019a9000-0000-7000-8000-000000000113';
update public.foods set assumption = 'Moong dal chilla stuffed with 35 g grated paneer, cooked with a little oil'
where id = '019a9000-0000-7000-8000-000000000116';
update public.foods set aliases = ARRAY['oats cheela', 'oats dosa']::text[]
where id = '019a9000-0000-7000-8000-000000000117';
update public.foods set aliases = ARRAY['hari chutney', 'pudina dhaniya chutney', 'chutney', 'green chutney']::text[], assumption = 'Fresh coriander, mint, green chilli and lemon'
where id = '019a9000-0000-7000-8000-000000000119';
update public.foods set aliases = ARRAY['red dosa chutney', 'tomato chutney', 'tamatar ki chutney']::text[]
where id = '019a9000-0000-7000-8000-00000000011b';
update public.foods set assumption = 'Rolled besan-buttermilk sheets with a tadka of sesame and coconut'
where id = '019a9000-0000-7000-8000-00000000011d';
update public.foods set assumption = 'Steamed moong sprouts tossed with onion, tomato, cucumber and lemon'
where id = '019a9000-0000-7000-8000-00000000011e';
update public.foods set assumption = 'Boiled kala chana with chopped onion, tomato, cucumber and lemon'
where id = '019a9000-0000-7000-8000-00000000011f';
update public.foods set aliases = ARRAY['kheera tamatar pyaz salad', 'indian green salad', 'salad']::text[]
where id = '019a9000-0000-7000-8000-000000000123';
update public.foods set aliases = ARRAY['veg raita', 'curd pachadi', 'koshimbir', 'onion raita', 'lauki raita', 'pudina raita', 'aloo raita', 'kheera raita', 'mix raita', 'bathua raita', 'pachadi']::text[], assumption = 'Home curd whisked with grated cucumber, tomato and roasted jeera'
where id = '019a9000-0000-7000-8000-000000000124';
update public.foods set aliases = ARRAY['bundi raita', 'raita']::text[]
where id = '019a9000-0000-7000-8000-000000000125';
update public.foods set aliases = ARRAY['punjabi samosa', 'singara', 'aloo samosa']::text[]
where id = '019a9000-0000-7000-8000-000000000129';
update public.foods set aliases = ARRAY['kanda bhaji', 'pyaz pakoda', 'bajji', 'palak pakora', 'pakora', 'pakoda', 'bhajiya']::text[]
where id = '019a9000-0000-7000-8000-00000000012a';
update public.foods set assumption = 'Mashed vegetable bhaji cooked in butter, with 2 buttered ladi pavs'
where id = '019a9000-0000-7000-8000-00000000012e';
update public.foods set assumption = 'Sprouted matki usal cooked in oil, with farsan and 2 ladi pavs'
where id = '019a9000-0000-7000-8000-00000000012f';
update public.foods set aliases = ARRAY['cucumber tomato sandwich', 'bombay sandwich', 'sandwich', 'veg sandwich']::text[]
where id = '019a9000-0000-7000-8000-000000000131';
update public.foods set name = 'Bread Omelette', aliases = ARRAY['bread omlet', 'anda bread', 'bread anda', 'egg toast', 'omelette toast']::text[], assumption = '2 eggs made into an omelette in 1 tsp oil, with 2 slices of bread'
where id = '019a9000-0000-7000-8000-000000000133';
update public.foods set aliases = ARRAY['prepared maggi', 'hostel maggi', 'maggi']::text[]
where id = '019a9000-0000-7000-8000-000000000135';
update public.foods set aliases = ARRAY['adrak chai', 'elaichi chai', 'indian tea', 'chai', 'tea', 'milk tea', 'doodh wali chai']::text[]
where id = '019a9000-0000-7000-8000-000000000137';
update public.foods set aliases = ARRAY['kaapi', 'milk coffee', 'coffee', 'nescafe']::text[]
where id = '019a9000-0000-7000-8000-000000000139';
update public.foods set aliases = ARRAY['meethi shikanji', 'lemonade', 'shikanji', 'lime soda']::text[]
where id = '019a9000-0000-7000-8000-00000000013d';
update public.foods set aliases = ARRAY['punjabi lassi', 'lassi']::text[]
where id = '019a9000-0000-7000-8000-00000000013e';
update public.foods set aliases = ARRAY['chawal ki kheer', 'pal payasam', 'kheer', 'payasam']::text[]
where id = '019a9000-0000-7000-8000-000000000142';
update public.foods set aliases = ARRAY['sheera', 'rava kesari', 'halwa', 'suji halwa']::text[]
where id = '019a9000-0000-7000-8000-000000000143';
update public.foods set aliases = ARRAY['kala jamun', 'pantua', 'langcha']::text[]
where id = '019a9000-0000-7000-8000-000000000145';
update public.foods set aliases = ARRAY['besan ke laddu', 'ladoo', 'laddu']::text[]
where id = '019a9000-0000-7000-8000-000000000146';
update public.foods set aliases = ARRAY['processed cheese slice', 'cheese', 'cheese slice']::text[]
where id = '019a9000-0000-7000-8000-000000000151';
update public.foods set aliases = ARRAY['makhan', 'table butter', 'butter']::text[]
where id = '019a9000-0000-7000-8000-000000000153';
update public.foods set aliases = ARRAY['whey scoop', 'protein powder', 'wpc', 'whey', 'whey protein', 'protein']::text[]
where id = '019a9000-0000-7000-8000-00000000015f';
update public.foods set aliases = ARRAY['maida bread', 'white bread slice', 'bread', 'white bread']::text[]
where id = '019a9000-0000-7000-8000-00000000017f';
update public.foods set aliases = ARRAY['pav bread', 'bun', 'pav', 'ladi pav']::text[]
where id = '019a9000-0000-7000-8000-000000000180';
update public.foods set aliases = ARRAY['roasted papad', 'appalam', 'papad']::text[]
where id = '019a9000-0000-7000-8000-000000000181';
update public.foods set aliases = ARRAY['parle g', 'chai biscuit', 'biscuit', 'biscuits']::text[]
where id = '019a9000-0000-7000-8000-000000000185';
update public.foods set aliases = ARRAY['bhujia', 'bikaneri bhujia', 'namkeen', 'sev', 'ratlami sev']::text[]
where id = '019a9000-0000-7000-8000-00000000018b';
update public.foods set aliases = ARRAY['potato wafers', 'lays packet', 'chips']::text[]
where id = '019a9000-0000-7000-8000-00000000018d';
update public.foods set aliases = ARRAY['jam']::text[]
where id = '019a9000-0000-7000-8000-000000000192';
update public.foods set aliases = ARRAY['aam ka achar', 'mango pickle', 'oorugai', 'nimbu achar', 'mirchi achar', 'garlic pickle', 'pickle', 'achar']::text[]
where id = '019a9000-0000-7000-8000-000000000193';
update public.foods set aliases = ARRAY['urad dal', 'white urad dal']::text[]
where id = '019a9000-0000-7000-8000-0000000001a1';
update public.foods set assumption = '1 katori (150 g) Punjabi chole with 2 fried bhature (160 g)'
where id = '019a9000-0000-7000-8000-0000000001a2';
update public.foods set assumption = 'Mixed vegetables and paneer in cashew-cream korma gravy made with oil'
where id = '019a9000-0000-7000-8000-0000000001a5';
update public.foods set assumption = 'Fenugreek leaves and peas in cream-cashew white gravy made with a little oil'
where id = '019a9000-0000-7000-8000-0000000001a6';
update public.foods set aliases = ARRAY['aloo tamatar', 'aloo ki sabzi', 'aloo rassa', 'aloor torkari']::text[]
where id = '019a9000-0000-7000-8000-0000000001a7';
update public.foods set aliases = ARRAY['gobhi matar', 'gobi masala', 'phool gobi sabzi', 'gobhi ki sabzi', 'gobhi masala', 'gobhi', 'gobi']::text[]
where id = '019a9000-0000-7000-8000-0000000001a8';
update public.foods set aliases = ARRAY['gajar matar sabzi', 'carrot peas', 'gajar ki sabzi']::text[]
where id = '019a9000-0000-7000-8000-0000000001a9';
update public.foods set aliases = ARRAY['arbi', 'arvi', 'colocasia', 'seppankizhangu', 'arbi ki sabzi']::text[]
where id = '019a9000-0000-7000-8000-0000000001aa';
update public.foods set aliases = ARRAY['jackfruit sabzi', 'kathal masala', 'raw jackfruit curry', 'echor']::text[]
where id = '019a9000-0000-7000-8000-0000000001ab';
update public.foods set aliases = ARRAY['pumpkin sabzi', 'petha sabzi', 'sitaphal sabzi', 'kumhra', 'kaddu']::text[]
where id = '019a9000-0000-7000-8000-0000000001ac';
update public.foods set assumption = 'Chicken cooked in oil with an onion, curd and cashew korma gravy'
where id = '019a9000-0000-7000-8000-0000000001ae';
update public.foods set assumption = 'Boneless fish chunks marinated in curd, spices and a little oil, grilled'
where id = '019a9000-0000-7000-8000-0000000001b0';
update public.foods set assumption = 'Paratha fried in oil, wrapped around 1 egg, onion and sauces'
where id = '019a9000-0000-7000-8000-0000000001b1';
update public.foods set assumption = 'Paratha cooked in oil, wrapped around tikka chicken, onion and chutney'
where id = '019a9000-0000-7000-8000-0000000001b2';
update public.foods set aliases = ARRAY['paneer roll', 'paneer frankie']::text[], assumption = 'Paratha cooked in oil, wrapped around paneer tikka, onion and chutney'
where id = '019a9000-0000-7000-8000-0000000001b3';
update public.foods set aliases = ARRAY['chowmein', 'chow mein', 'veg noodles', 'hakka noodles', 'noodles']::text[]
where id = '019a9000-0000-7000-8000-0000000001b8';
update public.foods set aliases = ARRAY['pizza', 'cheese pizza', 'veg pizza', 'paneer pizza']::text[]
where id = '019a9000-0000-7000-8000-0000000001be';
update public.foods set aliases = ARRAY['aloo tikki burger', 'veg burger', 'burger']::text[]
where id = '019a9000-0000-7000-8000-0000000001bf';
update public.foods set aliases = ARRAY['red pasta', 'masala pasta', 'arrabbiata', 'pasta']::text[]
where id = '019a9000-0000-7000-8000-0000000001c3';
update public.foods set aliases = ARRAY['mathiya', 'namak para', 'namak pare', 'nimki']::text[]
where id = '019a9000-0000-7000-8000-0000000001c5';
update public.foods set aliases = ARRAY['jilebi']::text[]
where id = '019a9000-0000-7000-8000-0000000001ce';
update public.foods set aliases = ARRAY['rosogolla', 'rasagola', 'rajbhog']::text[]
where id = '019a9000-0000-7000-8000-0000000001cf';
update public.foods set aliases = ARRAY['barfi', 'burfi', 'mawa barfi', 'khoya barfi', 'pista barfi']::text[]
where id = '019a9000-0000-7000-8000-0000000001d3';
update public.foods set aliases = ARRAY['pedha', 'doodh peda', 'mathura peda', 'dharwad peda', 'palkova']::text[]
where id = '019a9000-0000-7000-8000-0000000001d9';
update public.foods set aliases = ARRAY['mosambi juice', 'santra juice', 'orange juice', 'juice']::text[]
where id = '019a9000-0000-7000-8000-0000000001dc';
update public.foods set aliases = ARRAY['badam doodh', 'almond milk indian', 'kesar milk', 'kesar doodh']::text[]
where id = '019a9000-0000-7000-8000-0000000001df';
update public.foods set aliases = ARRAY['malai cream', 'cooking cream', 'amul fresh cream', 'cream', 'malai', 'fresh cream']::text[]
where id = '019a9000-0000-7000-8000-0000000001e9';
update public.foods set assumption = 'Wings marinated in curd, spices and a little oil, grilled; edible weight'
where id = '019a9000-0000-7000-8000-0000000001ee';
update public.foods set assumption = 'Minced mutton with spices on a skewer, grilled and brushed with a little oil'
where id = '019a9000-0000-7000-8000-0000000001f0';
update public.foods set assumption = 'Leavened maida flatbread with a little oil in it, cooked on tawa or tandoor'
where id = '019a9000-0000-7000-8000-0000000001f1';
update public.foods set aliases = '{}'::text[]
where id = '019a9000-0000-7000-8000-0000000001f3';
update public.foods set assumption = 'Vegetables cooked with moong dal and coconut, with a small tadka'
where id = '019a9000-0000-7000-8000-0000000001f8';
update public.foods set assumption = 'Grilled paneer in spiced onion-tomato-cream gravy made with oil'
where id = '019a9000-0000-7000-8000-0000000001fb';
update public.foods set assumption = 'Baked rice-lentil batter cake with lauki and sesame, made with oil'
where id = '019a9000-0000-7000-8000-0000000001fd';
update public.foods set aliases = ARRAY['fafda gathiya', 'gathiya', 'ganthiya']::text[]
where id = '019a9000-0000-7000-8000-0000000001fe';
update public.foods set assumption = 'Wheat dumplings simmered in sweet-sour toor dal with a small tadka'
where id = '019a9000-0000-7000-8000-0000000001ff';
update public.foods set aliases = ARRAY['chikki', 'gud chikki', 'lonavala chikki']::text[]
where id = '019a9000-0000-7000-8000-000000000205';

-- Sabzi
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-000000000210', 'Sukhi Aloo ki Sabzi (Dry Potato)', ARRAY['aloo sabzi', 'aloo ki sukhi sabzi', 'sukhe aloo', 'sukha aloo', 'aloo fry', 'batata bhaji', 'aloo bhaja', 'bombay potato', 'potato fry', 'urulai roast', 'aloo bhujia sabzi']::text[], 157.0, 2.4, 20.3, 7.9, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Diced potatoes fried with spices in 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000211', 'Aloo Gobhi Matar', ARRAY['aloo gobi matar', 'gobhi aloo matar', 'aloo matar gobhi', 'potato cauliflower peas']::text[], 122.0, 3.4, 14.8, 6.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Potato, cauliflower and peas cooked dry with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000212', 'Aloo Beans ki Sabzi', ARRAY['aloo beans', 'beans aloo', 'aloo french beans', 'aloo fali', 'aloo phaliyan', 'beans ki sabzi']::text[], 118.0, 2.4, 15.1, 6.0, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Potato and French beans with spices and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000213', 'Aloo Gajar Matar', ARRAY['aloo gajar', 'gajar aloo', 'aloo gajar ki sabzi', 'carrot potato peas']::text[], 134.0, 3.2, 17.8, 6.1, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Potato, carrot and peas with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000214', 'Aloo Patta Gobhi (Cabbage Potato)', ARRAY['aloo cabbage', 'cabbage potato', 'aloo bandh gobhi', 'kobi batata', 'patta gobhi aloo', 'aloo patta gobi']::text[], 108.0, 2.1, 13.1, 6.0, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Cabbage and potato cooked dry with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000215', 'Aloo Bhindi', ARRAY['aloo bhindi ki sabzi', 'bhindi aloo', 'potato okra']::text[], 139.0, 2.6, 16.2, 7.9, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Okra and potato fried with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000216', 'Aloo Pyaz ki Sabzi', ARRAY['aloo pyaz', 'pyaz aloo', 'pyaz ki sabzi', 'aloo pyaaz', 'onion potato']::text[], 138.0, 2.4, 19.8, 6.0, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Potato and onion with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000217', 'Aloo Parwal ki Sabzi (Pointed Gourd)', ARRAY['aloo parwal', 'parwal aloo', 'aloo potol', 'potoler dalna', 'bharwa parwal', 'potol', 'parval aloo']::text[], 116.0, 2.6, 13.8, 6.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Pointed gourd and potato with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000218', 'Aloo Karela', ARRAY['aloo karela ki sabzi', 'karela aloo', 'karela batata']::text[], 128.0, 2.1, 13.8, 7.9, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Bitter gourd and potato fried with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000219', 'Soya Aloo ki Sabzi', ARRAY['soya aloo', 'aloo soya', 'aloo soyabean', 'aloo nutri', 'nutri aloo', 'nutrela aloo', 'soya chunks aloo']::text[], 118.0, 6.5, 12.8, 4.9, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Soya chunks and potato in onion-tomato gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000021a', 'Dahi Wale Aloo (Potato in Curd)', ARRAY['dahi aloo', 'dahi wale aloo', 'aloo dahi', 'dahi ke aloo', 'mathura ke aloo']::text[], 101.0, 2.9, 12.7, 4.6, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Potatoes in a thin curd gravy with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000021b', 'Lasaniya Batata (Garlic Potato)', ARRAY['lasaniya batata', 'lahsuni aloo', 'lasuni aloo', 'garlic potato', 'lahsun aloo']::text[], 158.0, 2.7, 20.6, 7.9, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Potatoes in red garlic paste with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000021c', 'Dosa Aloo Masala', ARRAY['aloo masala', 'dosa masala', 'dosa ka aloo', 'poori masala', 'potato palya', 'potato masala', 'urulai masala']::text[], 112.0, 2.3, 17.6, 3.9, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Mashed potato and onion with mustard seeds and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000021d', 'Kurkuri Bhindi (Crispy Okra)', ARRAY['kurkuri bhindi', 'crispy bhindi', 'bhindi kurkuri', 'fried okra', 'karari bhindi']::text[], 277.0, 7.1, 26.1, 17.3, '[{"unit":"katori","grams":60},{"unit":"plate","grams":120}]'::jsonb, 'Thin okra in a gram flour coat, deep fried, about 2 tsp oil soaked in per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000021e', 'Bharwa Bhindi (Stuffed Okra)', ARRAY['bharwa bhindi', 'bharva bhindi', 'stuffed bhindi', 'masala stuffed okra', 'bhindi sambhariya', 'bharli bhendi']::text[], 159.0, 4.9, 14.8, 10.3, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Okra filled with spiced gram flour, cooked in 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000021f', 'Dahi Bhindi (Okra in Curd)', ARRAY['dahi bhindi', 'dahi wali bhindi', 'bhindi raita', 'vendakkai pachadi', 'bhindi kadhi']::text[], 96.0, 3.0, 8.2, 6.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried okra in a curd gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000220', 'Bharwa Karela (Stuffed Bitter Gourd)', ARRAY['bharwa karela', 'bharva karela', 'stuffed karela', 'bharela karela', 'masala karela', 'kalonji karela']::text[], 126.0, 2.7, 11.6, 8.5, '[{"unit":"piece","grams":45},{"unit":"katori","grams":120}]'::jsonb, 'Bitter gourd filled with onion and spices, cooked in 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000221', 'Achari Baingan', ARRAY['achari baigan', 'achaari baingan', 'khatte baingan', 'dahi baingan', 'pickle brinjal']::text[], 118.0, 2.1, 11.0, 8.4, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Brinjal cooked with pickle spices, a little curd and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000222', 'Baingan Bhaja (Fried Brinjal)', ARRAY['baingan bhaja', 'begun bhaja', 'baingan fry', 'brinjal fry', 'baigan fry', 'fried brinjal', 'vangyache kaap']::text[], 190.0, 1.8, 13.1, 15.5, '[{"unit":"slice","grams":40},{"unit":"plate","grams":120}]'::jsonb, 'Thick brinjal slices fried in mustard oil, about 1.5 tsp oil soaked in per slice', 'recipe'),
  ('019a9000-0000-7000-8000-000000000223', 'Baingan Chokha (Roasted, Little Oil)', ARRAY['baingan chokha', 'baigan chokha', 'tamatar chokha', 'tomato chokha', 'chokha', 'begun pora']::text[], 55.0, 1.7, 9.6, 1.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fire-roasted brinjal mashed with tomato, garlic and 0.5 tsp raw mustard oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000224', 'Suran ki Sabzi (Yam)', ARRAY['suran', 'jimikand', 'jimmikand', 'zimikand', 'yam sabzi', 'elephant yam', 'senai', 'ol']::text[], 145.0, 2.5, 20.6, 6.1, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Yam cooked with onion, tomato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000225', 'Kundru ki Sabzi (Ivy Gourd / Tindora)', ARRAY['kundru', 'tindora', 'tendli', 'tindli', 'tondli', 'kovakkai', 'dondakaya', 'tondekai', 'ivy gourd', 'tendli bhaji']::text[], 90.0, 2.2, 7.4, 6.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Ivy gourd fried with onion and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000226', 'Gawar Phali ki Sabzi (Cluster Beans)', ARRAY['gawar', 'gawar phali', 'guar', 'gavar', 'gwar phali', 'guar phali', 'gavar bhaji', 'cluster beans', 'kothavarangai', 'goru chikkudu']::text[], 108.0, 3.9, 12.3, 6.4, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Cluster beans with a little potato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000227', 'Sem ki Sabzi (Flat Beans)', ARRAY['sem', 'sem phali', 'sem ki phali', 'papdi ki sabzi', 'valor papdi', 'surti papdi', 'avarakkai', 'chikkudukaya', 'flat beans']::text[], 121.0, 3.8, 13.8, 6.3, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Flat green beans with a little potato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000228', 'Shalgam ki Sabzi (Turnip)', ARRAY['shalgam', 'shaljam', 'shalgum', 'turnip', 'turnip sabzi', 'gonglu']::text[], 102.0, 1.7, 11.6, 6.1, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Turnip with onion, tomato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000229', 'Mooli ki Sabzi (Radish with Leaves)', ARRAY['mooli sabzi', 'mooli bhujia', 'mooli bhaji', 'mooli saag', 'mooli ka saag', 'radish sabzi', 'mullangi poriyal']::text[], 81.0, 2.0, 6.1, 6.1, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Radish and its leaves with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000022a', 'Chukandar ki Sabzi (Beetroot Poriyal)', ARRAY['chukandar sabzi', 'beetroot sabzi', 'beetroot poriyal', 'beetroot thoran', 'beetroot palya']::text[], 106.0, 2.0, 11.9, 6.3, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Beetroot with fresh coconut and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000022b', 'Gajar Beans Poriyal (Carrot Beans)', ARRAY['carrot beans poriyal', 'carrot poriyal', 'gajar beans', 'beans carrot', 'carrot beans', 'carrot palya']::text[], 98.0, 1.7, 10.5, 6.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Carrot and beans with fresh coconut and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000022c', 'Palak ki Sabzi (Plain Spinach)', ARRAY['palak', 'palak sabzi', 'palak bhaji', 'palak saag', 'sauteed spinach', 'keerai masiyal', 'palakura']::text[], 102.0, 5.3, 9.0, 6.4, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Chopped spinach cooked down with garlic and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000022d', 'Methi ki Sabzi (Fenugreek Leaves)', ARRAY['methi sabzi', 'methi bhaji', 'methi saag', 'methi ki bhaji', 'menthikura']::text[], 121.0, 5.6, 10.2, 6.8, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Fresh fenugreek leaves with onion and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000022e', 'Chaulai ka Saag (Amaranth Leaves)', ARRAY['chaulai', 'cholai', 'chaulai saag', 'lal saag', 'laal saag', 'lal bhaji', 'keerai', 'keerai poriyal', 'thotakura', 'amaranth leaves']::text[], 98.0, 4.4, 9.0, 6.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Amaranth leaves with garlic and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000022f', 'Bathua ka Saag', ARRAY['bathua', 'bathua saag', 'bathuwa', 'bathua ki sabzi', 'bathua bhaji']::text[], 111.0, 5.5, 12.7, 5.6, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Bathua leaves mashed with a little maize flour and 1.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000230', 'Chana Saag (Gram Leaves)', ARRAY['chane ka saag', 'chana ka saag', 'chana bhaji', 'chane ki bhaji', 'gram leaves']::text[], 107.0, 5.1, 12.6, 4.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Tender gram plant leaves mashed with maize flour and 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000231', 'Suva ki Sabzi (Dill with Moong Dal)', ARRAY['suva', 'sowa', 'shepu', 'shepu bhaji', 'suva bhaji', 'sabbasige', 'dill leaves', 'dill']::text[], 135.0, 6.3, 14.5, 6.8, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Dill leaves with moong dal and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000232', 'Kamal Kakdi ki Sabzi (Lotus Stem)', ARRAY['kamal kakdi', 'lotus stem', 'lotus root', 'nadru', 'nadru yakhni', 'bhee', 'bhein', 'kamal kakri']::text[], 106.0, 2.3, 15.0, 4.9, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Lotus stem in onion-tomato gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000233', 'Sahjan ki Sabzi (Drumstick Curry)', ARRAY['sahjan ki phali', 'drumstick curry', 'drumstick sabzi', 'saragva', 'murungakkai curry', 'munagakaya', 'sheng bhaji']::text[], 98.0, 2.6, 12.0, 5.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Drumstick and potato curry with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000234', 'Arbi Curry (Colocasia in Gravy)', ARRAY['arbi curry', 'arbi gravy', 'arbi rasedar', 'dahi arbi', 'arbi ki sabzi rasedar', 'chamadumpa']::text[], 112.0, 1.5, 15.7, 5.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Colocasia in a tomato and curd gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000235', 'Kantola ki Sabzi (Spiny Gourd)', ARRAY['kantola', 'kakoda', 'kakora', 'kartoli', 'kakrol', 'spiny gourd', 'kankoda']::text[], 95.0, 2.5, 9.1, 6.4, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Spiny gourd fried with onion and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000236', 'Chichinda ki Sabzi (Snake Gourd)', ARRAY['chichinda', 'snake gourd', 'padwal', 'pudalangai', 'potlakaya', 'chachinda']::text[], 89.0, 2.0, 8.1, 5.9, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Snake gourd with a little moong dal, coconut and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000237', 'Kacche Papite ki Sabzi (Raw Papaya)', ARRAY['papite ki sabzi', 'kaccha papita', 'raw papaya sabzi', 'papaya sabzi', 'sambharo', 'papaya sambharo']::text[], 81.0, 1.6, 9.6, 4.3, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Raw papaya with spices and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000238', 'Kache Kele ke Kofte (Raw Banana Kofta)', ARRAY['kele ke kofte', 'kela kofta', 'kele ka kofta', 'raw banana kofta', 'kacche kele ke kofte']::text[], 166.0, 2.3, 19.4, 9.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried raw banana balls in onion-tomato gravy, 3 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000239', 'Matar ki Sabzi (Green Peas)', ARRAY['matar sabzi', 'sukhe matar', 'matar ki ghugni', 'hare matar', 'peas sabzi', 'green peas sabzi', 'vatana bhaji']::text[], 138.0, 5.4, 16.2, 6.3, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Green peas with onion, tomato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000023a', 'Matar ka Nimona (Ground Peas Curry)', ARRAY['nimona', 'matar nimona', 'hare matar ka nimona', 'peas curry']::text[], 103.0, 3.4, 12.1, 5.0, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Coarsely ground green peas with potato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000023b', 'Shimla Mirch Besan (Capsicum with Gram Flour)', ARRAY['shimla mirch besan', 'besan shimla mirch', 'shimla mirch ki sabzi', 'capsicum sabzi', 'capsicum besan', 'capsicum zunka']::text[], 142.0, 3.8, 13.7, 8.8, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Capsicum with roasted gram flour and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000023c', 'Bharwa Shimla Mirch (Stuffed Capsicum)', ARRAY['bharwa shimla mirch', 'bharva shimla mirch', 'stuffed capsicum', 'stuffed bell pepper', 'stuffed shimla mirch']::text[], 119.0, 3.2, 13.2, 6.6, '[{"unit":"capsicum","grams":150}]'::jsonb, 'One capsicum filled with potato and a little paneer, 1.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-00000000023d', 'Corn Capsicum Masala', ARRAY['corn masala', 'corn capsicum', 'makai ki sabzi', 'corn curry', 'corn sabzi', 'baby corn masala']::text[], 117.0, 2.5, 14.9, 6.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Sweet corn and capsicum in onion-tomato gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000023e', 'Sev Tamatar ki Sabzi', ARRAY['sev tamatar', 'sev tameta', 'sev tameta nu shaak', 'sev bhaji', 'sev ki sabzi', 'shev bhaji', 'sev tomato']::text[], 145.0, 2.7, 12.1, 10.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Tomato gravy with gram flour sev on top, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000023f', 'Papad ki Sabzi', ARRAY['papad sabzi', 'papad curry', 'papad ki sabji', 'methi papad']::text[], 109.0, 4.1, 9.7, 6.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Roasted papad in a curd gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000240', 'Mangodi ki Sabzi (Moong Dal Drops)', ARRAY['mangodi', 'mangodi aloo', 'moong wadi', 'moong vadi', 'badi ki sabzi', 'bari ki sabzi', 'mungodi']::text[], 119.0, 4.3, 14.8, 5.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Sun-dried moong dal drops with potato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000241', 'Aloo Wadi (Punjabi Urad Dumplings)', ARRAY['aloo wadi', 'aloo vadi', 'aloo wadiyan', 'wadiyan', 'amritsari wadi', 'urad wadi', 'aloo badi']::text[], 127.0, 3.9, 17.2, 5.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Dried urad dal dumplings with potato and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000242', 'Ker Sangri', ARRAY['ker sangri ki sabzi', 'sangri', 'sangri ki sabzi', 'panchkuta', 'panchkutta']::text[], 184.0, 5.2, 18.5, 10.6, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Dried desert beans and berries cooked in 2.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000243', 'Veg Kolhapuri', ARRAY['vegetable kolhapuri', 'mix veg kolhapuri', 'kolhapuri sabzi']::text[], 134.0, 2.7, 12.3, 9.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mixed vegetables in a spicy coconut gravy with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000244', 'Veg Handi (Creamy Mixed Veg)', ARRAY['veg handi', 'veg jaipuri', 'veg makhanwala', 'diwani handi', 'subz handi', 'veg makhani', 'mix veg gravy']::text[], 126.0, 2.7, 11.5, 8.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mixed vegetables in a cream and cashew gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000245', 'Veg Jalfrezi', ARRAY['vegetable jalfrezi', 'veg kadai', 'kadai veg', 'kadhai veg', 'kadai vegetable']::text[], 79.0, 1.6, 8.6, 5.0, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Capsicum, carrot, beans and cauliflower in tomato masala with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000246', 'Veg Kurma (South Indian)', ARRAY['veg kurma', 'vegetable kurma', 'vegetable korma', 'kurma', 'saagu', 'sagu']::text[], 113.0, 2.3, 11.2, 7.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mixed vegetables in ground coconut gravy with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000247', 'Sauteed Vegetables (Light Oil)', ARRAY['sauteed vegetables', 'sauteed veggies', 'stir fried vegetables', 'stir fry vegetables', 'grilled vegetables', 'exotic vegetables', 'broccoli stir fry']::text[], 73.0, 2.4, 8.4, 4.1, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Broccoli, carrot, beans, capsicum and mushroom tossed in 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000248', 'Palak Chole (Chickpeas with Spinach)', ARRAY['palak chole', 'chole palak', 'chana palak', 'palak chana', 'saag chana']::text[], 136.0, 5.7, 16.4, 6.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chickpeas in spinach gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000249', 'Palak Tofu', ARRAY['tofu palak', 'matar tofu', 'tofu curry', 'tofu sabzi']::text[], 126.0, 8.9, 6.3, 8.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '60 g tofu in spinach gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000024a', 'Soya Chaap Masala (Gravy)', ARRAY['soya chaap', 'chaap', 'chaap masala', 'soya chaap curry', 'soya chaap gravy', 'kadai chaap', 'chaap gravy']::text[], 195.0, 8.2, 18.2, 10.6, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '60 g soya chaap in onion-tomato gravy with a little cream and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000024b', 'Soya Chaap Tikka (Tandoori / Malai)', ARRAY['soya chaap tikka', 'malai chaap', 'tandoori chaap', 'afghani chaap', 'chaap tikka', 'malai soya chaap']::text[], 252.0, 13.1, 25.9, 11.3, '[{"unit":"piece","grams":35},{"unit":"plate (6)","grams":210}]'::jsonb, 'Soya chaap in curd and cream, cooked in a tandoor, about 2 tsp butter per plate', 'recipe'),
  ('019a9000-0000-7000-8000-00000000024c', 'Sai Bhaji (Sindhi Spinach and Dal)', ARRAY['sai bhaji', 'sindhi sai bhaji', 'sindhi saag']::text[], 90.0, 4.3, 11.2, 3.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Spinach, chana dal and vegetables mashed together with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000024d', 'Shukto (Bengali Mixed Veg)', ARRAY['shukto', 'sukto', 'shuktoni']::text[], 102.0, 2.0, 13.0, 5.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Bitter gourd, potato, raw banana and brinjal with a little milk and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000024e', 'Labra (Bengali Mixed Veg)', ARRAY['labra', 'chorchori', 'charchari', 'chochchori', 'santula']::text[], 100.0, 1.7, 11.3, 6.0, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Pumpkin, potato, brinjal and cabbage with 1.5 tsp mustard oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000024f', 'Mochar Ghonto (Banana Flower)', ARRAY['mochar ghonto', 'mocha ghonto', 'banana flower', 'vazhaipoo', 'vazhaipoo poriyal', 'kele ke phool']::text[], 123.0, 2.3, 10.8, 8.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Banana flower with potato, coconut and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000250', 'Dhokar Dalna (Lentil Cake Curry)', ARRAY['dhokar dalna', 'dhoka dalna', 'dhokar']::text[], 156.0, 4.7, 16.1, 8.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried lentil cakes and potato in gravy, 2.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000251', 'Alu chi Patal Bhaji (Colocasia Leaves)', ARRAY['patal bhaji', 'aluchi bhaji', 'alu chi bhaji', 'aluche fatfate', 'arbi ke patte ki sabzi']::text[], 105.0, 4.8, 11.2, 5.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Colocasia leaves with chana dal, peanuts, jaggery and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000252', 'Olan (Ash Gourd in Coconut Milk)', ARRAY['olan', 'ash gourd curry', 'kumbalanga curry', 'safed petha ki sabzi', 'ash gourd']::text[], 80.0, 1.9, 5.8, 6.0, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Ash gourd and a few beans in coconut milk with 0.5 tsp coconut oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000253', 'Erissery (Pumpkin and Beans)', ARRAY['erissery', 'erisseri', 'mathanga erissery']::text[], 102.0, 2.8, 10.1, 6.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Pumpkin and beans with ground coconut and 1 tsp coconut oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000254', 'Theeyal (Roasted Coconut Curry)', ARRAY['theeyal', 'ulli theeyal', 'ulli curry']::text[], 114.0, 1.1, 8.2, 9.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Small onions in roasted coconut and tamarind gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000255', 'Vatha Kulambu (Tamarind Gravy)', ARRAY['vatha kulambu', 'vathal kuzhambu', 'kara kulambu', 'kara kuzhambu', 'puli kulambu', 'ennai kathirikai kulambu', 'pulusu', 'vankaya pulusu', 'bendakaya pulusu', 'gojju']::text[], 100.0, 1.2, 10.9, 6.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Brinjal and onion in a thick tamarind gravy with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000256', 'Veg Stew (Kerala Ishtu)', ARRAY['veg stew', 'vegetable stew', 'ishtu', 'kerala stew', 'appam stew']::text[], 102.0, 1.5, 8.9, 7.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Potato, carrot and beans in coconut milk with 0.5 tsp coconut oil per katori', 'recipe');

-- Paneer
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-000000000257', 'Paneer Do Pyaza', ARRAY['paneer do pyaaza', 'paneer do piaza', 'pyaz paneer']::text[], 177.0, 8.2, 7.0, 13.7, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '60 g paneer with plenty of onion and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000258', 'Paneer Lababdar', ARRAY['paneer lababdaar', 'paneer angara', 'paneer handi', 'paneer kolhapuri', 'paneer patiala']::text[], 209.0, 8.8, 6.3, 17.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '60 g paneer in a rich tomato, cashew and cream gravy with 1 tsp butter and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000259', 'Paneer Jalfrezi', ARRAY['paneer jhalfrezi', 'paneer capsicum', 'paneer shimla mirch', 'shimla mirch paneer']::text[], 160.0, 7.6, 6.2, 12.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '55 g paneer with capsicum in tomato masala, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000025a', 'Paneer Pasanda', ARRAY['paneer pasand', 'stuffed paneer curry', 'paneer kofta', 'paneer kofta curry']::text[], 247.0, 9.5, 8.4, 20.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried, stuffed paneer slices in cashew gravy, 2.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000025b', 'Methi Paneer', ARRAY['paneer methi', 'methi malai paneer', 'paneer methi malai']::text[], 191.0, 8.6, 5.6, 15.6, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '55 g paneer with fenugreek leaves in a light cream gravy, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000025c', 'Paneer Kali Mirch (White Gravy)', ARRAY['paneer kali mirch', 'kali mirch paneer', 'paneer korma', 'white gravy paneer', 'malai paneer', 'paneer malai']::text[], 209.0, 9.2, 5.6, 17.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, '60 g paneer in white cashew and curd gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000025d', 'Paneer 65 (Fried)', ARRAY['paneer 65', 'fried paneer', 'crispy paneer', 'paneer fry', 'paneer popcorn', 'paneer nuggets']::text[], 354.0, 14.7, 16.0, 26.6, '[{"unit":"plate","grams":150},{"unit":"piece","grams":15}]'::jsonb, 'Paneer cubes in a thin spiced coat, deep fried, about 3.5 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-00000000025e', 'Paneer Manchurian', ARRAY['paneer manchurian dry', 'paneer manchurian gravy']::text[], 244.0, 9.5, 13.4, 17.4, '[{"unit":"katori","grams":150},{"unit":"plate","grams":200}]'::jsonb, 'Fried paneer in garlic and soy sauce, 2.5 tsp oil per katori', 'recipe');

-- Dal and beans
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-00000000025f', 'Langar Dal (Black Urad and Chana)', ARRAY['langar dal', 'langar wali dal', 'maa chole ki dal', 'maa chole', 'urad chana dal', 'kali dal', 'kaali dal', 'amritsari dal']::text[], 106.0, 5.2, 13.8, 3.7, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Whole black urad and chana dal cooked slowly with 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000260', 'Sukhi Moong Dal (Dry)', ARRAY['sukhi moong dal', 'sookhi moong dal', 'dry moong dal', 'sukhi dal', 'moong dal sabzi', 'sukhi urad dal']::text[], 174.0, 8.4, 21.7, 6.3, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Moong dal cooked dry so each grain stays whole, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000261', 'Gujarati Dal / Amti (Sweet and Sour)', ARRAY['gujarati dal', 'amti', 'aamti', 'katachi amti', 'meethi dal', 'khatti meethi dal']::text[], 110.0, 4.1, 15.4, 4.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Thin toor dal with jaggery, tamarind and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000262', 'Cholar Dal (Bengali Chana Dal)', ARRAY['cholar dal', 'chholar dal', 'bengali chana dal', 'narkel cholar dal']::text[], 126.0, 4.8, 15.3, 5.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chana dal with coconut pieces, a little sugar and 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000263', 'Tomato Pappu / Khatti Dal', ARRAY['tomato pappu', 'khatti dal', 'tomato dal', 'tamatar dal', 'andhra pappu', 'pappu', 'mamidikaya pappu', 'hyderabadi dal']::text[], 98.0, 4.2, 13.6, 3.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Toor dal cooked with tomato and tamarind, 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000264', 'Gongura Pappu (Sorrel Leaf Dal)', ARRAY['gongura pappu', 'gongura dal', 'gongura', 'ambadi dal', 'ambadi bhaji']::text[], 100.0, 4.3, 13.6, 3.6, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Toor dal with sour sorrel leaves and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000265', 'Methi Dal (Fenugreek Leaf Dal)', ARRAY['methi dal', 'dal methi', 'methi moong dal', 'menthikura pappu']::text[], 99.0, 5.2, 12.0, 3.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Moong dal with fenugreek leaves and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000266', 'Matar ki Dal (Split Peas)', ARRAY['matar ki dal', 'matar dal', 'yellow peas dal', 'split pea dal', 'vatana dal']::text[], 101.0, 4.8, 13.6, 3.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Yellow split peas with onion, tomato and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000267', 'Ragda (White Peas Curry)', ARRAY['ragda', 'safed matar', 'white peas', 'white peas curry', 'matra', 'vatana usal', 'sukha matar', 'safed vatana']::text[], 128.0, 6.5, 18.7, 3.6, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Dried white peas in a thick curry with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000268', 'Kulthi ki Dal (Horse Gram)', ARRAY['kulthi', 'kulthi dal', 'kulith', 'kollu', 'horse gram', 'ulavalu', 'ulavacharu', 'hurali', 'gahat dal']::text[], 95.0, 4.4, 12.4, 3.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Horse gram with onion, tomato and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000269', 'Vaal Usal (Field Beans)', ARRAY['vaal', 'vaal usal', 'val usal', 'dalimbi usal', 'vaal dal', 'lilva', 'avarekalu', 'field beans']::text[], 126.0, 5.7, 16.3, 4.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Field beans with coconut, a little jaggery and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000026a', 'Soybean Curry (Whole Beans)', ARRAY['soyabean ki sabzi', 'soyabean', 'soyabean curry', 'soybean curry', 'bhatt ki dal', 'bhatt ki churkani']::text[], 125.0, 7.4, 8.8, 7.0, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Whole soybeans in onion-tomato gravy with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000026b', 'Sindhi Kadhi', ARRAY['sindhi kadi', 'sindhi curry']::text[], 78.0, 2.3, 9.7, 3.7, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Roasted gram flour and tamarind curry with vegetables, 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000026c', 'Moru Curry (Kerala Curd Curry)', ARRAY['moru curry', 'moru kachiyathu', 'mor kuzhambu', 'mor kulambu', 'pulissery', 'kalan', 'majjiga pulusu', 'majjige huli']::text[], 89.0, 2.4, 4.4, 7.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Spiced curd curry with ground coconut and 1 tsp coconut oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000026d', 'Sundal (Chickpeas with Coconut)', ARRAY['sundal', 'chana sundal', 'kondakadalai sundal', 'channa sundal', 'peanut sundal']::text[], 175.0, 7.3, 22.8, 6.6, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Chickpeas tossed dry with fresh coconut and 0.75 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000026e', 'Dal Baati Churma (Plate)', ARRAY['dal baati churma', 'dal bati churma', 'dal bati', 'dal baati plate']::text[], 276.0, 6.9, 36.3, 11.5, '[{"unit":"plate","grams":315}]'::jsonb, 'Two baatis with ghee, a katori of mixed dal and a small helping of sweet churma', 'recipe'),
  ('019a9000-0000-7000-8000-00000000026f', 'Dal Pakwan (Plate)', ARRAY['dal pakwan', 'pakwan', 'sindhi dal pakwan']::text[], 237.0, 6.1, 29.7, 10.7, '[{"unit":"plate","grams":230}]'::jsonb, 'Two fried flour crisps with chana dal, onion and tamarind chutney', 'recipe');

-- Breads
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-000000000270', 'Dal Paratha', ARRAY['dal parantha', 'dal ka paratha', 'chana dal paratha', 'moong dal paratha']::text[], 254.0, 9.2, 42.4, 5.8, '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb, 'Wheat paratha filled with spiced dal, cooked in 1 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000271', 'Palak Paratha', ARRAY['palak parantha', 'spinach paratha', 'bathua paratha', 'palak ka paratha']::text[], 261.0, 8.1, 43.3, 7.1, '[{"unit":"medium paratha","grams":75},{"unit":"small paratha","grams":55},{"unit":"large paratha","grams":105}]'::jsonb, 'Wheat paratha with spinach in the dough, cooked in 1 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000272', 'Mix Veg Paratha', ARRAY['veg paratha', 'vegetable paratha', 'mixed paratha', 'mixed veg paratha', 'gajar paratha', 'lauki paratha']::text[], 224.0, 6.6, 38.4, 5.5, '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb, 'Wheat paratha filled with mixed vegetables, cooked in 1 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000273', 'Matar Paratha (Green Peas)', ARRAY['matar paratha', 'matar parantha', 'peas paratha', 'matar ka paratha']::text[], 232.0, 7.7, 38.8, 5.7, '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb, 'Wheat paratha filled with mashed peas, cooked in 1 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000274', 'Cheese Paratha', ARRAY['cheese parantha', 'cheese chilli paratha', 'cheese garlic paratha']::text[], 294.0, 11.6, 36.0, 11.9, '[{"unit":"medium paratha","grams":90},{"unit":"small paratha","grams":70},{"unit":"large paratha","grams":125}]'::jsonb, 'Wheat paratha filled with 25 g cheese, cooked in 1 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-000000000275', 'Keema Paratha', ARRAY['kheema paratha', 'mutton keema paratha', 'chicken keema paratha', 'chicken paratha']::text[], 273.0, 12.6, 34.4, 9.9, '[{"unit":"medium paratha","grams":100},{"unit":"small paratha","grams":75},{"unit":"large paratha","grams":140}]'::jsonb, 'Wheat paratha filled with minced mutton, cooked in 1 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000276', 'Mughlai Paratha (Egg and Keema)', ARRAY['mughlai paratha', 'moglai paratha', 'moghlai paratha', 'baida roti']::text[], 278.0, 10.2, 24.9, 15.0, '[{"unit":"paratha","grams":160},{"unit":"half","grams":80}]'::jsonb, 'Flour paratha folded over egg and mince, shallow fried in 3.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000277', 'Kothu Parotta (with Egg)', ARRAY['kothu parotta', 'kottu parotta', 'kothu roti', 'egg kothu parotta', 'kothu']::text[], 205.0, 5.8, 23.7, 9.6, '[{"unit":"plate","grams":250},{"unit":"katori","grams":120}]'::jsonb, 'Shredded parotta tossed with egg, onion and gravy, 4 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-000000000278', 'Paneer Kulcha', ARRAY['paneer stuffed kulcha', 'onion kulcha', 'pyaz kulcha', 'gobhi kulcha', 'masala kulcha']::text[], 288.0, 10.3, 39.3, 9.8, '[{"unit":"medium kulcha","grams":105},{"unit":"small kulcha","grams":80},{"unit":"large kulcha","grams":135}]'::jsonb, 'Stuffed tandoor bread with 28 g paneer, brushed with 1 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-000000000279', 'Cheese Naan', ARRAY['cheese garlic naan', 'stuffed naan', 'paneer naan', 'cheese chilli naan']::text[], 306.0, 10.7, 41.0, 10.6, '[{"unit":"medium naan","grams":105},{"unit":"small naan","grams":80},{"unit":"large naan","grams":135}]'::jsonb, 'Naan filled with 26 g cheese, brushed with 1 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-00000000027a', 'Keema Naan', ARRAY['kheema naan', 'keema kulcha', 'keema stuffed naan']::text[], 284.0, 11.7, 39.9, 8.1, '[{"unit":"medium naan","grams":105},{"unit":"small naan","grams":80},{"unit":"large naan","grams":135}]'::jsonb, 'Naan filled with minced mutton, brushed with 1 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-00000000027b', 'Khasta Roti', ARRAY['khasta roti', 'roghani roti', 'roghni naan']::text[], 360.0, 8.7, 51.0, 14.0, '[{"unit":"medium roti","grams":70},{"unit":"small roti","grams":55},{"unit":"large roti","grams":95}]'::jsonb, 'Crisp tandoor roti with 2 tsp ghee in the dough', 'recipe'),
  ('019a9000-0000-7000-8000-00000000027c', 'Sheermal (Sweet Saffron Bread)', ARRAY['sheermal', 'shirmal', 'taftan', 'bakarkhani', 'baqarkhani']::text[], 367.0, 7.4, 54.2, 12.9, '[{"unit":"medium sheermal","grams":80},{"unit":"small sheermal","grams":60},{"unit":"large sheermal","grams":110}]'::jsonb, 'Soft baked bread made with milk, a little sugar and 2 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-00000000027d', 'Koki (Sindhi Onion Roti)', ARRAY['koki', 'sindhi koki']::text[], 328.0, 8.0, 47.5, 12.5, '[{"unit":"medium koki","grams":80},{"unit":"small koki","grams":60},{"unit":"large koki","grams":110}]'::jsonb, 'Thick onion roti cooked in 2 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-00000000027e', 'Dal Puri (Bedmi / Radhaballavi)', ARRAY['dal puri', 'dal poori', 'bedmi puri', 'bedmi', 'bedai', 'radhaballavi', 'radhaballabhi', 'urad dal puri', 'stuffed puri']::text[], 364.0, 10.8, 48.4, 15.3, '[{"unit":"medium puri","grams":42},{"unit":"small puri","grams":30},{"unit":"large puri","grams":55}]'::jsonb, 'Puri filled with spiced urad dal, deep fried, about 1.25 tsp oil soaked in', 'recipe'),
  ('019a9000-0000-7000-8000-00000000027f', 'Masala Puri (Methi / Palak)', ARRAY['masala poori', 'methi puri', 'methi poori', 'palak puri', 'palak poori', 'tikhi puri', 'tikhat puri']::text[], 372.0, 9.6, 48.3, 16.5, '[{"unit":"medium puri","grams":30},{"unit":"small puri","grams":20},{"unit":"large puri","grams":45}]'::jsonb, 'Spiced puri with leaves in the dough, deep fried, about 1 tsp oil soaked in', 'recipe'),
  ('019a9000-0000-7000-8000-000000000280', 'Kuttu ki Puri (Buckwheat, for Fasts)', ARRAY['kuttu puri', 'kuttu poori', 'kuttu ki poori', 'kuttu ki roti', 'kuttu paratha', 'vrat ki puri', 'singhare ki puri']::text[], 363.0, 8.0, 46.7, 18.0, '[{"unit":"puri","grams":34}]'::jsonb, 'Buckwheat and potato puri, deep fried, about 1.25 tsp oil soaked in', 'recipe'),
  ('019a9000-0000-7000-8000-000000000281', 'Rajgira Paratha (Amaranth, for Fasts)', ARRAY['rajgira paratha', 'rajgira roti', 'rajgira thepla', 'ramdana roti', 'amaranth roti']::text[], 310.0, 8.6, 43.9, 11.6, '[{"unit":"medium paratha","grams":60},{"unit":"small paratha","grams":45},{"unit":"large paratha","grams":80}]'::jsonb, 'Amaranth flour and potato paratha cooked in 1 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000282', 'Kachori Sabzi (Plate)', ARRAY['kachori sabzi', 'kachori sabji', 'khasta kachori sabzi', 'kachori aloo']::text[], 216.0, 4.6, 25.4, 10.6, '[{"unit":"plate","grams":250}]'::jsonb, 'Two kachoris with a katori of potato gravy', 'recipe'),
  ('019a9000-0000-7000-8000-000000000283', 'Chole Kulche (Plate)', ARRAY['chole kulche', 'chole kulcha', 'chhole kulche', 'matar kulcha', 'matar kulche', 'kulche chole']::text[], 217.0, 7.5, 34.4, 5.5, '[{"unit":"plate","grams":290}]'::jsonb, 'Two small kulchas with a katori of chole', 'recipe');

-- Rice
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-000000000284', 'Mushroom Biryani / Pulao', ARRAY['mushroom biryani', 'mushroom pulao', 'mushroom rice', 'mushroom fried rice']::text[], 161.0, 3.2, 25.8, 5.0, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice cooked with mushrooms and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000285', 'Paneer Biryani', ARRAY['paneer dum biryani', 'paneer rice', 'paneer fried rice']::text[], 212.0, 6.6, 24.4, 9.9, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice with 35 g paneer and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000286', 'Kathal Biryani (Jackfruit)', ARRAY['kathal biryani', 'jackfruit biryani', 'kathal pulao']::text[], 178.0, 3.2, 26.4, 6.6, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice with raw jackfruit and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000287', 'Corn Pulao', ARRAY['corn rice', 'sweet corn rice', 'makai pulao', 'sweet corn pulao']::text[], 169.0, 2.8, 28.3, 5.0, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice with sweet corn and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000288', 'Chana Pulao (Chickpea Rice)', ARRAY['chana pulao', 'chole pulao', 'chana biryani', 'chickpea rice', 'kabuli chana pulao']::text[], 174.0, 3.9, 27.5, 5.4, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice with chickpeas and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000289', 'Tawa Pulao (Mumbai Style)', ARRAY['tawa pulao', 'tava pulao', 'pav bhaji pulao', 'mumbai pulao', 'bombay pulao']::text[], 173.0, 3.2, 28.1, 5.3, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Rice tossed on a flat pan with vegetables, pav bhaji masala and 2 tsp butter per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000028a', 'Masale Bhaat (Maharashtrian Rice)', ARRAY['masale bhaat', 'masale bhat', 'masala bhat', 'masala bhaat', 'masala rice', 'tendli bhaat']::text[], 180.0, 3.3, 26.5, 6.8, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Spiced rice with ivy gourd, peas and brinjal, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000028b', 'Vangi Bath (Brinjal Rice)', ARRAY['vangi bath', 'vangibath', 'vangi bhath', 'brinjal rice', 'kathirikai sadam']::text[], 168.0, 3.0, 25.9, 6.0, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Rice with spiced brinjal and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000028c', 'Pudina Rice (Mint)', ARRAY['pudina rice', 'mint rice', 'pudina pulao', 'coriander rice', 'kothamalli sadam', 'hariyali pulao', 'curry leaf rice']::text[], 164.0, 2.5, 25.8, 5.5, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Rice tossed in ground mint and coriander with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000028d', 'Schezwan Fried Rice', ARRAY['schezwan rice', 'szechuan rice', 'szechwan fried rice', 'triple schezwan rice', 'chilli garlic rice', 'singapore rice']::text[], 168.0, 2.7, 25.9, 5.9, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Rice with vegetables and hot schezwan sauce, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000028e', 'Chicken Pulao (Yakhni)', ARRAY['chicken pulao', 'chicken pulav', 'chicken yakhni pulao', 'murgh pulao']::text[], 186.0, 8.6, 23.7, 5.9, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice cooked in chicken stock with chicken and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000028f', 'Chicken Mandi (with Rice)', ARRAY['mandi', 'chicken mandi', 'mutton mandi', 'arabian mandi', 'chicken kabsa', 'kabsa']::text[], 204.0, 9.5, 26.0, 6.5, '[{"unit":"plate","grams":350},{"unit":"katori","grams":150}]'::jsonb, 'Smoky rice and roast chicken with nuts and 1.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000290', 'Mutton Pulao (Yakhni)', ARRAY['mutton pulao', 'yakhni pulao', 'mutton yakhni pulao', 'tehari', 'gosht pulao']::text[], 195.0, 8.2, 23.3, 7.2, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice cooked in mutton stock with mutton and 1.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000291', 'Keema Biryani', ARRAY['kheema biryani', 'keema pulao', 'kheema pulao', 'keema rice']::text[], 187.0, 7.6, 23.5, 6.9, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice layered with minced mutton, 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000292', 'Prawn Biryani', ARRAY['prawns biryani', 'jhinga biryani', 'prawn pulao', 'shrimp biryani', 'chemmeen biryani', 'prawn fried rice']::text[], 176.0, 8.4, 23.6, 5.2, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice layered with prawns, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000293', 'Fish Biryani', ARRAY['machli biryani', 'meen biryani', 'fish pulao']::text[], 198.0, 8.7, 23.6, 7.4, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Basmati rice layered with fried fish, 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000294', 'Sambar Rice', ARRAY['sambar sadam', 'sambhar rice', 'sambar bath', 'sambar chawal']::text[], 117.0, 2.6, 19.1, 3.4, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Soft rice mixed with sambar and 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000295', 'Rasam Rice', ARRAY['rasam sadam', 'rasam chawal', 'charu annam']::text[], 93.0, 2.0, 17.1, 1.8, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Soft rice mixed with rasam and 0.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000296', 'Pakhala (Water Rice with Curd)', ARRAY['pakhala', 'pakhala bhata', 'panta bhat', 'poita bhat', 'pazhaya sadam', 'fermented rice', 'water rice']::text[], 56.0, 1.3, 11.6, 0.3, '[{"unit":"bowl","grams":300},{"unit":"katori","grams":150}]'::jsonb, 'Cooked rice left in water overnight, with a spoon of curd', 'recipe'),
  ('019a9000-0000-7000-8000-000000000297', 'Palak Khichdi', ARRAY['spinach khichdi', 'hariyali khichdi', 'palak dal khichdi']::text[], 106.0, 3.5, 15.7, 3.3, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Rice and moong dal with spinach and 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000298', 'Bajra Khichdi (Millet)', ARRAY['bajra khichdi', 'bajre ki khichdi', 'millet khichdi', 'jowar khichdi', 'bajre ka khichda']::text[], 110.0, 3.6, 15.2, 4.0, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Pearl millet and moong dal with 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000299', 'Kadhi Khichdi (Plate)', ARRAY['kadhi khichdi', 'khichdi kadhi']::text[], 105.0, 3.9, 16.0, 2.8, '[{"unit":"plate","grams":270}]'::jsonb, 'A katori of moong khichdi with a small bowl of Gujarati kadhi', 'recipe'),
  ('019a9000-0000-7000-8000-00000000029a', 'Samak Khichdi (Rice for Fasts)', ARRAY['samak khichdi', 'samak rice', 'samak ke chawal', 'sama rice', 'vrat ke chawal', 'samvat rice', 'moraiyo', 'bhagar', 'varai']::text[], 135.0, 2.5, 18.8, 4.8, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Barnyard millet with potato, peanuts and 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000029b', 'Meethe Chawal (Zarda)', ARRAY['zarda', 'meethe chawal', 'sweet rice', 'kesar rice', 'kesari bhat', 'gur wale chawal', 'narali bhat']::text[], 227.0, 2.5, 40.9, 6.0, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Sweet saffron rice with raisins and 1.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000029c', 'Sweet Pongal (Sakkarai Pongal)', ARRAY['sweet pongal', 'sakkarai pongal', 'chakkara pongal', 'chakkarai pongal', 'bellam pongal', 'meetha pongal']::text[], 216.0, 2.6, 36.0, 7.0, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Rice and moong dal cooked with jaggery and 2 tsp ghee per katori', 'recipe');

-- Breakfast and South Indian
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-00000000029d', 'Idli Sambar (Plate)', ARRAY['idli sambar', 'idli sambhar', 'idly sambar', 'sambar idli', 'idli sambar chutney']::text[], 114.0, 3.7, 18.4, 2.8, '[{"unit":"plate (2 idlis)","grams":270}]'::jsonb, 'Two idlis with a katori of sambar and a spoon of coconut chutney', 'recipe'),
  ('019a9000-0000-7000-8000-00000000029e', 'Podi Idli (Ghee and Spice Powder)', ARRAY['podi idli', 'ghee podi idli', 'mini idli', 'masala idli', 'idli fry', 'fried idli', 'tawa idli']::text[], 204.0, 5.1, 29.6, 7.1, '[{"unit":"plate (2 idlis)","grams":113}]'::jsonb, 'Two idlis tossed in spiced lentil powder and 1.5 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-00000000029f', 'Ghee Roast Dosa (Paper Dosa)', ARRAY['ghee roast dosa', 'paper dosa', 'ghee dosa', 'butter dosa', 'paper roast', 'ghee roast']::text[], 277.0, 5.5, 38.2, 11.0, '[{"unit":"dosa","grams":85}]'::jsonb, 'Large thin crisp dosa roasted in 2 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a0', 'Onion Dosa', ARRAY['onion masala dosa', 'onion rava dosa', 'onion roast', 'podi dosa']::text[], 205.0, 4.4, 31.4, 6.8, '[{"unit":"dosa","grams":105}]'::jsonb, 'Dosa with chopped onion pressed in, 1.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a1', 'Mysore Masala Dosa', ARRAY['mysore dosa', 'benne dosa', 'benne masala dosa', 'davangere benne dosa']::text[], 191.0, 4.3, 28.9, 6.5, '[{"unit":"dosa","grams":150}]'::jsonb, 'Dosa with red garlic chutney, potato filling and 2.5 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a2', 'Paneer Dosa', ARRAY['paneer masala dosa', 'paneer butter masala dosa', 'schezwan paneer dosa']::text[], 219.0, 8.2, 23.1, 10.7, '[{"unit":"dosa","grams":145}]'::jsonb, 'Dosa filled with 40 g spiced paneer, 1.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a3', 'Cheese Dosa', ARRAY['cheese masala dosa', 'cheese corn dosa', 'cheese chilli dosa', 'jini dosa', 'pizza dosa']::text[], 252.0, 9.4, 29.3, 10.6, '[{"unit":"dosa","grams":105}]'::jsonb, 'Dosa with 28 g cheese and 1 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a4', 'Egg Dosa', ARRAY['muttai dosa', 'mutta dosa', 'anda dosa', 'egg uttapam', 'egg appam']::text[], 207.0, 8.5, 25.1, 7.7, '[{"unit":"dosa","grams":125}]'::jsonb, 'Dosa with one egg spread on it, 1 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a5', 'Atta Dosa (Wheat)', ARRAY['wheat dosa', 'atta dosa', 'godhuma dosa', 'atta cheela', 'atta chilla', 'wheat flour dosa', 'gehu ka cheela']::text[], 202.0, 5.4, 32.1, 6.4, '[{"unit":"dosa","grams":80}]'::jsonb, 'Thin wheat flour pancake with onion and 1 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a6', 'Suji Uttapam (Rava)', ARRAY['rava uttapam', 'suji uttapam', 'sooji uttapam', 'suji cheela', 'suji chilla', 'rava cheela', 'sooji cheela', 'suji pancake']::text[], 168.0, 5.0, 25.7, 5.0, '[{"unit":"medium uttapam","grams":115},{"unit":"small uttapam","grams":80},{"unit":"large uttapam","grams":150}]'::jsonb, 'Semolina and curd pancake with vegetables and 1 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a7', 'Rasam Vada', ARRAY['rasa vada', 'rasam vadai']::text[], 119.0, 4.0, 14.2, 5.1, '[{"unit":"vada + rasam","grams":180}]'::jsonb, 'One fried urad vada left to soak in rasam', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a8', 'Mysore Bonda (Punugulu)', ARRAY['mysore bonda', 'punugulu', 'goli baje', 'mangalore bajji', 'mysore bajji', 'ulundu bonda']::text[], 342.0, 6.6, 45.6, 14.6, '[{"unit":"bonda","grams":40},{"unit":"plate (4)","grams":160}]'::jsonb, 'Flour and curd dumplings, deep fried, about 4.5 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002a9', 'Ragi Mudde (Finger Millet Ball)', ARRAY['ragi mudde', 'mudde', 'ragi sangati', 'ragi ball', 'ragi kali', 'kali']::text[], 108.0, 2.3, 23.0, 0.5, '[{"unit":"ball","grams":200},{"unit":"small ball","grams":120}]'::jsonb, 'Ragi flour cooked in water and rolled into a ball, no ghee', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002aa', 'Uggani (Puffed Rice Upma)', ARRAY['uggani', 'murmura upma', 'susla', 'borugula upma', 'mandakki oggarane', 'puffed rice upma']::text[], 194.0, 3.2, 26.6, 8.5, '[{"unit":"katori","grams":100},{"unit":"plate","grams":180}]'::jsonb, 'Soaked puffed rice tossed with onion, peanuts and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ab', 'Bread Upma', ARRAY['bread poha', 'masala bread', 'bread masala', 'bread usli']::text[], 218.0, 5.2, 30.7, 8.6, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Bread pieces tossed with onion, tomato, peanuts and 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ac', 'Dahi Chura (Flattened Rice and Curd)', ARRAY['dahi chura', 'dahi chuda', 'chura dahi', 'dahi poha', 'doi chire', 'curd poha', 'gopalkala']::text[], 141.0, 3.6, 26.4, 2.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Soaked flattened rice with curd and jaggery', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ad', 'Chura Matar (Banarasi Poha)', ARRAY['chura matar', 'chuda matar', 'banarasi poha', 'matar poha', 'banarasi chura matar']::text[], 188.0, 3.9, 28.5, 6.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Flattened rice with green peas and 1.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ae', 'Puttu Kadala (Plate)', ARRAY['puttu kadala', 'puttu and kadala', 'puttu kadala curry']::text[], 153.0, 5.1, 26.1, 3.1, '[{"unit":"plate","grams":300}]'::jsonb, 'Puttu with a katori of black chickpea curry', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002af', 'Butter Toast', ARRAY['toast butter', 'bread butter', 'bread toast', 'toast', 'buttered toast']::text[], 369.0, 7.4, 51.9, 14.4, '[{"unit":"plate (2 slices)","grams":52},{"unit":"slice","grams":26}]'::jsonb, 'Two toasted slices with 2 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b0', 'Bread Jam', ARRAY['bread and jam', 'jam bread', 'jam toast', 'bread butter jam']::text[], 270.0, 5.4, 58.4, 1.6, '[{"unit":"slice","grams":40},{"unit":"plate (2 slices)","grams":80}]'::jsonb, 'One slice of bread with a heaped spoon of jam', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b1', 'Cheese Sandwich', ARRAY['cheese toast', 'cheese grilled sandwich', 'grilled cheese sandwich', 'chilli cheese toast', 'cheese chutney sandwich']::text[], 282.0, 9.5, 31.4, 13.1, '[{"unit":"sandwich","grams":100}]'::jsonb, 'Two slices with 25 g cheese and 1.5 tsp butter, grilled', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b2', 'Chicken Sandwich', ARRAY['grilled chicken sandwich', 'chicken mayo sandwich', 'chicken club sandwich', 'club sandwich']::text[], 224.0, 13.8, 26.9, 6.5, '[{"unit":"sandwich","grams":122}]'::jsonb, 'Two slices with 40 g cooked chicken and 1 tbsp mayonnaise', 'recipe');

-- Chicken
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-0000000002b3', 'Chicken Tikka Masala', ARRAY['murgh tikka masala', 'chicken tikka gravy', 'chicken tikka curry']::text[], 161.0, 12.7, 4.7, 10.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Grilled chicken in tomato and cream gravy with 1 tsp butter and 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b4', 'Chicken Do Pyaza', ARRAY['murgh do pyaza', 'chicken do pyaaza', 'chicken do piaza']::text[], 142.0, 12.1, 5.5, 8.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken with plenty of onion and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b5', 'Chicken Changezi / Handi', ARRAY['chicken changezi', 'murgh changezi', 'chicken handi', 'murgh handi', 'handi chicken', 'chicken angara', 'chicken lababdar', 'chicken patiala', 'chicken maharani']::text[], 172.0, 13.0, 5.1, 11.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken in a rich onion, tomato and cashew gravy with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b6', 'Murgh Malai / Kali Mirch (White Gravy)', ARRAY['murgh malai', 'malai chicken', 'chicken malai', 'chicken kali mirch', 'murgh kali mirch', 'kali mirch chicken', 'afghani chicken', 'chicken afghani', 'chicken rezala', 'white chicken gravy']::text[], 171.0, 13.1, 4.5, 11.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken in white curd, cream and cashew gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b7', 'Methi Chicken', ARRAY['chicken methi', 'murgh methi', 'methi murgh', 'methi malai chicken']::text[], 144.0, 12.7, 4.4, 8.5, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken with fenugreek leaves and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b8', 'Chicken Chettinad / Kolhapuri', ARRAY['chicken chettinad', 'chettinad chicken', 'chettinadu chicken', 'chicken kolhapuri', 'kolhapuri chicken', 'chicken xacuti', 'xacuti', 'saoji chicken']::text[], 160.0, 12.2, 5.1, 10.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken in a hot roasted spice and coconut gravy with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002b9', 'Kerala Chicken Curry (Coconut)', ARRAY['kerala chicken curry', 'nadan kozhi curry', 'nadan chicken curry', 'varutharacha chicken', 'varutharacha kozhi curry', 'kozhi curry', 'malabar chicken curry', 'coconut chicken curry']::text[], 160.0, 11.5, 4.2, 11.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken in coconut gravy with 1.5 tsp coconut oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ba', 'Chicken Stew (Kerala Ishtu)', ARRAY['chicken stew', 'chicken ishtu', 'kerala chicken stew']::text[], 131.0, 9.5, 6.0, 7.9, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken, potato and carrot in thin coconut milk with 0.5 tsp coconut oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002bb', 'Chicken Vindaloo', ARRAY['vindaloo', 'goan chicken vindaloo', 'murgh vindaloo']::text[], 144.0, 12.8, 4.8, 8.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Chicken in a hot vinegar and garlic gravy with 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002bc', 'Murgh Musallam', ARRAY['chicken musallam', 'whole chicken masala', 'stuffed whole chicken']::text[], 188.0, 18.1, 3.8, 11.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Whole chicken cooked in nut and curd gravy, 2 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002bd', 'Chicken Ghee Roast (Mangalorean)', ARRAY['chicken ghee roast', 'ghee roast chicken', 'mangalorean ghee roast']::text[], 231.0, 20.2, 3.1, 15.2, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Chicken roasted in red spice paste with 3 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002be', 'Pepper Chicken (Dry)', ARRAY['pepper chicken dry', 'chicken pepper fry', 'milagu kozhi', 'chicken sukka', 'chicken varuval', 'kerala chicken roast', 'andhra chicken fry', 'kodi vepudu']::text[], 210.0, 21.9, 5.0, 11.4, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Chicken cooked dry with onion, black pepper and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002bf', 'Chicken Manchurian', ARRAY['chicken manchurian dry', 'chicken manchurian gravy']::text[], 169.0, 10.7, 10.2, 9.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried chicken pieces in garlic and soy sauce, 2.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c0', 'Garlic / Lemon Chicken (Indo-Chinese)', ARRAY['garlic chicken', 'lemon chicken', 'schezwan chicken', 'dragon chicken', 'honey chilli chicken', 'honey chicken', 'hot garlic chicken', 'kung pao chicken', 'ginger chicken']::text[], 187.0, 13.1, 10.9, 9.9, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried chicken in a sticky garlic or lemon sauce, 2.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c1', 'Chicken Pakora', ARRAY['chicken pakoda', 'chicken bhajiya', 'chicken fritters']::text[], 283.0, 21.3, 15.4, 14.8, '[{"unit":"plate","grams":150},{"unit":"piece","grams":20}]'::jsonb, 'Chicken in gram flour batter, deep fried, about 3.5 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c2', 'Chicken Nuggets / Popcorn Chicken', ARRAY['chicken nuggets', 'popcorn chicken', 'chicken popcorn', 'chicken fingers', 'chicken strips', 'chicken tenders', 'nuggets']::text[], 284.0, 18.4, 16.4, 15.7, '[{"unit":"plate (6)","grams":108},{"unit":"nugget","grams":18}]'::jsonb, 'Breaded chicken pieces, deep fried, about 3 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c3', 'Chicken Cutlet', ARRAY['chicken tikki', 'chicken patty', 'chicken chop', 'chicken croquette']::text[], 230.0, 15.0, 15.3, 11.9, '[{"unit":"cutlet","grams":60}]'::jsonb, 'Minced chicken and potato patty in breadcrumbs, shallow fried in about 1 tsp oil', 'recipe');

-- Mutton and other meat
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-0000000002c4', 'Mutton Korma', ARRAY['mutton qorma', 'gosht korma', 'lamb korma', 'mutton rezala', 'mutton handi']::text[], 191.0, 13.6, 4.8, 13.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mutton in curd and cashew gravy with 2 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c5', 'Laal Maas (Rajasthani Mutton)', ARRAY['laal maas', 'lal maas', 'rajasthani mutton', 'mutton kolhapuri', 'kolhapuri mutton', 'tambda rassa', 'saoji mutton']::text[], 194.0, 13.8, 5.0, 13.3, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mutton in a hot red chilli gravy with 2.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c6', 'Kosha Mangsho (Bengali Mutton)', ARRAY['kosha mangsho', 'mutton kosha', 'mutton kasha', 'kasha mangsho', 'bhuna mutton', 'mutton bhuna', 'bhuna gosht']::text[], 200.0, 13.8, 7.2, 13.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mutton cooked slowly with onion till thick, 2.5 tsp mustard oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c7', 'Mutton Sukka / Fry', ARRAY['mutton sukka', 'mutton fry', 'mutton chukka', 'mutton pepper fry', 'mutton roast', 'mutton sukha', 'mutton varuval', 'mutton dry']::text[], 263.0, 20.9, 4.9, 18.1, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Mutton cooked dry with onion, coconut and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c8', 'Mutton Chops', ARRAY['mutton chaap', 'mutton champ', 'lamb chops', 'burra kebab', 'barra kebab', 'champ masala']::text[], 271.0, 26.8, 2.2, 17.2, '[{"unit":"plate","grams":150},{"unit":"chop","grams":50}]'::jsonb, 'Chops in curd and spices, grilled with 2 tsp oil per plate, weighed without the bone', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002c9', 'Boti Kebab (Mutton Tikka)', ARRAY['boti kebab', 'boti kabab', 'mutton tikka', 'mutton boti', 'lamb tikka']::text[], 247.0, 25.6, 1.7, 15.1, '[{"unit":"plate","grams":150},{"unit":"piece","grams":25}]'::jsonb, 'Mutton pieces in curd and spices, grilled with 1.5 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ca', 'Shami Kebab', ARRAY['shami kabab', 'shaami kebab', 'mutton shami kebab', 'chicken shami kebab']::text[], 286.0, 20.4, 11.0, 18.0, '[{"unit":"kebab","grams":45},{"unit":"plate (4)","grams":180}]'::jsonb, 'Mince and chana dal patty, shallow fried in about 0.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002cb', 'Galouti Kebab', ARRAY['galouti kabab', 'galawati kebab', 'galawat', 'tunday kebab', 'tunde kabab', 'kakori kebab']::text[], 299.0, 19.4, 7.0, 21.7, '[{"unit":"kebab","grams":35},{"unit":"plate (4)","grams":140}]'::jsonb, 'Very soft minced mutton patty, fried in about 0.5 tsp ghee', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002cc', 'Nihari', ARRAY['nalli nihari', 'nahari', 'mutton nihari']::text[], 137.0, 10.6, 3.7, 8.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mutton cooked overnight in a thick spiced gravy with 1.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002cd', 'Haleem', ARRAY['mutton haleem', 'chicken haleem', 'hyderabadi haleem', 'khichda', 'daleem']::text[], 159.0, 9.1, 10.4, 9.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mutton, broken wheat and dal pounded together with 2 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ce', 'Keema Pav (Plate)', ARRAY['keema pav', 'kheema pav', 'keema pao', 'kheema pao']::text[], 244.0, 13.4, 23.2, 10.9, '[{"unit":"plate","grams":245}]'::jsonb, 'A katori of minced mutton with two pavs toasted in 1 tsp butter', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002cf', 'Paya (Trotters Soup)', ARRAY['paya', 'paya soup', 'paaya', 'aatukaal paya', 'trotters', 'kharode']::text[], 64.0, 4.4, 1.1, 4.6, '[{"unit":"bowl","grams":250},{"unit":"katori","grams":150}]'::jsonb, 'Goat trotters in a thin spiced broth, 1 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d0', 'Kaleji Fry (Liver)', ARRAY['kaleji', 'kaleji fry', 'kaleji masala', 'liver fry', 'liver', 'chicken liver', 'mutton liver', 'liver masala']::text[], 207.0, 18.1, 6.9, 11.5, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Goat or chicken liver fried with onion and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d1', 'Bheja Fry (Brain Masala)', ARRAY['bheja fry', 'bheja masala', 'bheja', 'brain fry', 'mutton brain', 'maghaz']::text[], 188.0, 9.4, 4.4, 15.0, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Goat brain cooked with onion, tomato and 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d2', 'Keema Samosa', ARRAY['kheema samosa', 'mutton samosa', 'chicken samosa', 'lukhmi']::text[], 365.0, 12.5, 32.8, 20.4, '[{"unit":"samosa","grams":65},{"unit":"small samosa","grams":30}]'::jsonb, 'Samosa filled with minced mutton, deep fried, about 2 tsp oil soaked in', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d3', 'Pork Vindaloo', ARRAY['pork curry', 'goan pork', 'pork masala', 'pork fry', 'pandi curry', 'sorpotel']::text[], 172.0, 12.4, 4.5, 11.7, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Pork in a hot vinegar and garlic gravy with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d4', 'Duck Curry', ARRAY['duck roast', 'kerala duck curry', 'tharavu curry', 'duck masala', 'duck']::text[], 161.0, 11.7, 3.3, 11.2, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Duck in a light coconut gravy with 1.5 tsp oil per katori', 'recipe');

-- Fish and seafood
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-0000000002d5', 'Machher Jhol (Light Fish Curry)', ARRAY['machher jhol', 'macher jhol', 'maacher jhol', 'fish jhol', 'bengali fish curry', 'masor tenga', 'machli ka jhol', 'assamese fish curry']::text[], 107.0, 9.1, 4.0, 6.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Rohu and potato in a thin gravy with 1.5 tsp mustard oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d6', 'Machher Kalia (Rich Fish Curry)', ARRAY['machher kalia', 'macher kalia', 'rui kalia', 'katla kalia', 'doi maach', 'doi mach', 'dahi machli']::text[], 145.0, 11.0, 3.5, 9.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fried rohu in a thick onion and curd gravy with 2.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d7', 'Shorshe Ilish (Hilsa in Mustard)', ARRAY['shorshe ilish', 'sorshe ilish', 'ilish', 'hilsa', 'hilsa curry', 'ilish bhapa', 'bhapa ilish', 'mustard fish', 'sarson machli']::text[], 224.0, 14.9, 1.4, 17.9, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Hilsa, an oily fish, in ground mustard with 1.5 tsp mustard oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d8', 'Goan Fish Curry (Coconut)', ARRAY['goan fish curry', 'goa fish curry', 'malvani fish curry', 'mangalorean fish curry', 'mangalore fish curry', 'coconut fish curry']::text[], 131.0, 10.2, 4.7, 8.1, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fish in ground coconut and tamarind gravy with 1 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002d9', 'Meen Moilee (Fish in Coconut Milk)', ARRAY['meen moilee', 'fish moilee', 'fish molee', 'meen molly', 'fish molly']::text[], 147.0, 10.9, 2.0, 10.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Fish in mild coconut milk gravy with 1 tsp coconut oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002da', 'Patrani Machhi / Pollichathu (Banana Leaf)', ARRAY['patrani machhi', 'patra ni machhi', 'karimeen pollichathu', 'meen pollichathu', 'fish in banana leaf', 'paturi', 'machher paturi', 'karimeen']::text[], 182.0, 17.4, 4.0, 10.7, '[{"unit":"piece","grams":125}]'::jsonb, 'Fish in spice and coconut paste, cooked in a banana leaf with 1.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002db', 'Amritsari Fish (Fried)', ARRAY['amritsari fish', 'amritsari machli', 'fish pakora', 'fish pakoda', 'machli pakora', 'fish koliwada', 'batter fried fish']::text[], 254.0, 21.7, 12.0, 12.8, '[{"unit":"plate","grams":150},{"unit":"piece","grams":35}]'::jsonb, 'Fish in gram flour batter, deep fried, about 3 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002dc', 'Bangda Fry (Mackerel)', ARRAY['bangda fry', 'bangda', 'mackerel fry', 'mackerel', 'ayala fry', 'bangude fry', 'tawa bangda']::text[], 234.0, 22.3, 5.5, 13.7, '[{"unit":"fish","grams":110}]'::jsonb, 'One mackerel in spices and a little semolina, pan fried in 1.5 tsp oil, weighed without bones', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002dd', 'Sardine Fry (Mathi)', ARRAY['sardine fry', 'mathi fry', 'mathi', 'sardine', 'tarli fry', 'pedvey', 'mathi curry']::text[], 259.0, 22.9, 4.3, 17.0, '[{"unit":"plate","grams":120},{"unit":"fish","grams":30}]'::jsonb, 'Small sardines in spices, pan fried in 2 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002de', 'Bombil Fry (Bombay Duck)', ARRAY['bombil fry', 'bombil', 'bombay duck', 'bombay duck fry', 'bombil rava fry']::text[], 226.0, 18.0, 12.4, 11.6, '[{"unit":"plate (3)","grams":135},{"unit":"piece","grams":45}]'::jsonb, 'Bombil in a semolina coat, shallow fried, 3 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002df', 'Fish Fingers', ARRAY['fish finger', 'fish sticks', 'breaded fish', 'fish popcorn']::text[], 257.0, 17.0, 16.4, 13.3, '[{"unit":"plate (6)","grams":180},{"unit":"finger","grams":30}]'::jsonb, 'Breaded fish strips, deep fried, about 4 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e0', 'Fish Cutlet', ARRAY['fish chop', 'machher chop', 'macher chop', 'fish tikki', 'fish patty', 'meen cutlet']::text[], 202.0, 10.9, 15.7, 10.6, '[{"unit":"cutlet","grams":60}]'::jsonb, 'Fish and potato patty in breadcrumbs, shallow fried in about 1 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e1', 'Prawn Curry (Coconut Milk)', ARRAY['prawn curry', 'prawn malai curry', 'chingri malai curry', 'chemmeen curry', 'jhinga curry', 'shrimp curry', 'goan prawn curry', 'kolambi curry', 'prawn gravy']::text[], 150.0, 12.2, 2.7, 10.7, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Prawns in coconut milk gravy with 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e2', 'Prawn Fry', ARRAY['fried prawns', 'golden fried prawns', 'prawn koliwada', 'prawns koliwada', 'jhinga fry', 'prawn 65', 'chemmeen fry', 'kolambi fry']::text[], 248.0, 22.6, 11.9, 12.4, '[{"unit":"plate","grams":120},{"unit":"prawn","grams":12}]'::jsonb, 'Prawns in a thin spiced coat, deep fried, about 3 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e3', 'Crab Masala', ARRAY['crab curry', 'crab', 'crab roast', 'kekda', 'nandu masala', 'kurlya', 'njandu curry']::text[], 143.0, 11.7, 4.8, 8.8, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Crab meat in coconut masala with 2 tsp oil per katori, weighed without the shell', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e4', 'Squid Fry (Calamari)', ARRAY['squid fry', 'squid', 'calamari', 'squid roast', 'koonthal', 'koonthal roast', 'kanava']::text[], 195.0, 17.5, 6.9, 10.7, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Squid rings fried with onion, coconut and 2 tsp oil per katori', 'recipe');

-- Soups
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-0000000002e5', 'Tomato Soup', ARRAY['soup', 'cream of tomato soup', 'tomato shorba', 'tamatar ka shorba', 'tamatar soup']::text[], 50.0, 0.7, 6.4, 2.6, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Tomato soup thickened with cornflour, with a spoon of cream and 1 tsp butter per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e6', 'Sweet Corn Soup (Veg)', ARRAY['sweet corn soup', 'veg sweet corn soup', 'corn soup', 'sweetcorn soup', 'veg corn soup']::text[], 44.0, 0.7, 8.9, 0.9, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Crushed corn and vegetables thickened with cornflour, 0.25 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e7', 'Chicken Sweet Corn Soup', ARRAY['chicken corn soup', 'chicken manchow soup', 'chicken hot and sour soup', 'chicken sweetcorn soup']::text[], 56.0, 3.9, 6.9, 1.6, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Corn, chicken shreds and egg thickened with cornflour, 0.25 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e8', 'Hot and Sour Soup (Veg)', ARRAY['hot and sour soup', 'hot n sour soup', 'hot & sour soup', 'veg hot and sour soup']::text[], 39.0, 1.0, 5.8, 1.4, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Vegetables in a spicy, sour broth thickened with cornflour, 0.5 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002e9', 'Manchow Soup (with Fried Noodles)', ARRAY['manchow soup', 'veg manchow soup', 'manchow', 'manchao soup']::text[], 57.0, 0.9, 8.2, 2.3, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Garlic and soy broth with vegetables and crisp noodles on top, 1 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ea', 'Clear Vegetable Soup', ARRAY['clear soup', 'veg clear soup', 'vegetable soup', 'veg soup', 'lemon coriander soup', 'mix veg soup', 'cabbage soup', 'lauki soup']::text[], 16.0, 0.4, 2.5, 0.6, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Vegetables in a thin broth with 0.25 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002eb', 'Mushroom Soup (Cream)', ARRAY['mushroom soup', 'cream of mushroom soup', 'broccoli soup', 'cream of broccoli soup', 'almond broccoli soup']::text[], 62.0, 2.1, 5.0, 3.9, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Mushrooms in a milk and cream base with 1 tsp butter per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ec', 'Palak Soup (Spinach)', ARRAY['palak soup', 'spinach soup', 'palak shorba', 'cream of spinach soup']::text[], 32.0, 1.8, 3.4, 1.6, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Spinach with a little milk and 0.5 tsp butter per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ed', 'Dal Soup (Mulligatawny)', ARRAY['dal soup', 'dal shorba', 'lentil soup', 'mulligatawny', 'mulligatawny soup', 'moong soup', 'dal ka pani', 'dal pani']::text[], 43.0, 1.9, 5.4, 1.8, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Thin red lentil soup with 0.5 tsp oil per bowl', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ee', 'Mutton Soup (Shorba)', ARRAY['mutton soup', 'mutton shorba', 'shorba', 'yakhni', 'bone soup', 'bone broth', 'mutton bone soup']::text[], 34.0, 2.7, 1.0, 2.3, '[{"unit":"bowl","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Thin mutton broth with a little meat and 0.5 tsp oil per bowl', 'recipe');

-- Indo-Chinese
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-0000000002ef', 'Chilli Potato (Honey Chilli)', ARRAY['chilli potato', 'chili potato', 'honey chilli potato', 'dry chilli potato', 'crispy chilli potato']::text[], 215.0, 1.9, 29.2, 10.6, '[{"unit":"katori","grams":130},{"unit":"plate","grams":200}]'::jsonb, 'Fried potato fingers in a sweet and hot sauce, 3 tsp oil soaked in per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f0', 'Chilli Mushroom', ARRAY['mushroom chilli', 'mushroom manchurian', 'crispy mushroom', 'mushroom 65', 'garlic mushroom']::text[], 136.0, 3.6, 15.3, 7.3, '[{"unit":"katori","grams":130},{"unit":"plate","grams":200}]'::jsonb, 'Fried mushrooms with onion and capsicum in soy sauce, 2 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f1', 'Crispy Corn', ARRAY['crispy fried corn', 'corn salt and pepper', 'crispy baby corn', 'chilli baby corn', 'baby corn manchurian']::text[], 248.0, 3.4, 34.0, 12.5, '[{"unit":"plate","grams":150},{"unit":"katori","grams":90}]'::jsonb, 'Corn kernels in a thin coat, deep fried, about 3.5 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f2', 'Schezwan Noodles', ARRAY['schezwan hakka noodles', 'szechuan noodles', 'chilli garlic noodles', 'singapore noodles', 'garlic noodles']::text[], 157.0, 3.4, 22.3, 6.1, '[{"unit":"katori","grams":150},{"unit":"plate","grams":250},{"unit":"bowl","grams":200}]'::jsonb, 'Noodles tossed with vegetables and hot schezwan sauce, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f3', 'American Chopsuey', ARRAY['chopsuey', 'chop suey', 'veg chopsuey', 'chinese bhel', 'crispy noodles']::text[], 146.0, 2.4, 20.4, 6.3, '[{"unit":"plate","grams":300},{"unit":"katori","grams":150}]'::jsonb, 'Crisp fried noodles in a sweet and sour vegetable sauce, 4 tsp oil per plate', 'recipe');

-- Snacks and chaat
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-0000000002f4', 'Aloo Pakora', ARRAY['aloo pakoda', 'aloo bhajiya', 'aloo bajji', 'potato bajji', 'potato pakora', 'aloo ke pakode', 'baingan pakora', 'brinjal bajji', 'vazhakkai bajji']::text[], 286.0, 7.3, 30.2, 15.4, '[{"unit":"plate","grams":100},{"unit":"pakora","grams":20}]'::jsonb, 'Potato slices in gram flour batter, deep fried, about 3 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f5', 'Gobhi Pakora (Mixed Veg)', ARRAY['gobhi pakora', 'gobi pakora', 'gobhi pakoda', 'gobi bajji', 'veg pakora', 'mix veg pakora', 'mix pakora', 'vegetable pakora', 'gobi 65']::text[], 257.0, 7.5, 22.9, 15.6, '[{"unit":"plate","grams":100},{"unit":"pakora","grams":20}]'::jsonb, 'Cauliflower in gram flour batter, deep fried, about 3 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f6', 'Methi Pakora (Gota)', ARRAY['methi pakora', 'methi pakoda', 'methi gota', 'methi na gota', 'gota', 'methi bhajiya']::text[], 286.0, 9.6, 25.5, 16.2, '[{"unit":"plate","grams":100},{"unit":"pakora","grams":20}]'::jsonb, 'Fenugreek and gram flour fritters, deep fried, about 3 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f7', 'Moong Dal Pakora', ARRAY['moong dal pakoda', 'mangode', 'moongode', 'moong bhajiya', 'dal pakora', 'dal vada gujarati', 'dalwada', 'ram ladoo', 'moong dal vada']::text[], 262.0, 11.1, 28.3, 11.9, '[{"unit":"plate","grams":100},{"unit":"pakora","grams":20}]'::jsonb, 'Ground moong dal fritters, deep fried, about 2.5 tsp oil soaked in per plate', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f8', 'Bread Roll (Potato Stuffed)', ARRAY['bread roll', 'aloo bread roll', 'bread rolls', 'stuffed bread roll']::text[], 246.0, 3.9, 29.1, 13.0, '[{"unit":"roll","grams":75}]'::jsonb, 'Bread rolled around spiced potato, deep fried, about 2 tsp oil soaked in', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002f9', 'Veg Frankie / Kathi Roll', ARRAY['veg frankie', 'veg roll', 'veg kathi roll', 'vegetable roll', 'aloo roll', 'aloo frankie', 'veg wrap', 'soya roll']::text[], 205.0, 3.8, 29.8, 7.9, '[{"unit":"roll","grams":150}]'::jsonb, 'Flour roti rolled around potato and vegetables, 2 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002fa', 'Veg Puff (Patties)', ARRAY['veg puff', 'veg patties', 'vegetable puff', 'vegetable patties', 'aloo patties', 'aloo puff', 'patties', 'curry puff', 'paneer puff', 'paneer patties']::text[], 326.0, 4.9, 35.3, 18.3, '[{"unit":"puff","grams":90}]'::jsonb, 'Bakery puff pastry with a potato filling', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002fb', 'Chicken Puff', ARRAY['chicken patties', 'chicken pattice', 'mutton puff', 'meat puff']::text[], 335.0, 10.5, 29.0, 19.3, '[{"unit":"puff","grams":90}]'::jsonb, 'Bakery puff pastry with a chicken filling', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002fc', 'Egg Puff', ARRAY['egg patties', 'mutta puff', 'muttai puff', 'anda puff']::text[], 332.0, 7.1, 28.4, 20.8, '[{"unit":"puff","grams":95}]'::jsonb, 'Bakery puff pastry with half a hard-cooked egg and onion masala', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002fd', 'Pyaz Kachori (Onion)', ARRAY['pyaz kachori', 'pyaaz kachori', 'pyaz ki kachori', 'onion kachori', 'jodhpuri kachori']::text[], 334.0, 5.8, 36.9, 18.3, '[{"unit":"kachori","grams":90}]'::jsonb, 'Large crisp kachori with onion filling, deep fried', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002fe', 'Matar Kachori (Green Peas)', ARRAY['matar kachori', 'matar ki kachori', 'peas kachori', 'koraishutir kochuri', 'lilva kachori']::text[], 342.0, 6.6, 37.6, 18.4, '[{"unit":"kachori","grams":65},{"unit":"small kachori","grams":40}]'::jsonb, 'Kachori filled with green peas, deep fried', 'recipe'),
  ('019a9000-0000-7000-8000-0000000002ff', 'Raj Kachori', ARRAY['raj kachori chaat', 'kachori chaat', 'basket chaat', 'tokri chaat', 'katori chaat']::text[], 180.0, 4.4, 22.8, 8.2, '[{"unit":"piece","grams":180}]'::jsonb, 'One large crisp shell filled with potato, moong, curd, sweet chutney and sev', 'recipe'),
  ('019a9000-0000-7000-8000-000000000300', 'Aloo Tikki Chaat', ARRAY['tikki chaat', 'aloo tikki chole', 'tikki chole', 'dahi tikki']::text[], 196.0, 3.9, 27.3, 8.1, '[{"unit":"plate","grams":190}]'::jsonb, 'Two potato tikkis with curd, sweet and green chutney and sev', 'recipe'),
  ('019a9000-0000-7000-8000-000000000301', 'Samosa Chaat', ARRAY['samosa chole', 'samosa chana', 'samosa ragda']::text[], 208.0, 5.5, 26.1, 9.2, '[{"unit":"plate","grams":205}]'::jsonb, 'One samosa broken up with chole, curd, chutney and sev', 'recipe'),
  ('019a9000-0000-7000-8000-000000000302', 'Ragda Pattice', ARRAY['ragda patties', 'ragda pattis', 'ragda chaat']::text[], 176.0, 4.9, 25.1, 6.4, '[{"unit":"plate","grams":255}]'::jsonb, 'Two potato patties under white peas curry with chutney and sev', 'recipe'),
  ('019a9000-0000-7000-8000-000000000303', 'Chana Jor Garam', ARRAY['chana jor', 'chana chor garam', 'masala chana', 'chatpata chana']::text[], 254.0, 13.2, 39.4, 5.2, '[{"unit":"katori","grams":65},{"unit":"handful","grams":30}]'::jsonb, 'Flattened roasted chana with onion, tomato, lemon and a few drops of oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000304', 'Fruit Chaat', ARRAY['fruit salad', 'fruit bowl', 'mixed fruit', 'mix fruit', 'fruit plate', 'cut fruit']::text[], 65.0, 1.0, 16.0, 0.4, '[{"unit":"katori","grams":150},{"unit":"bowl","grams":250}]'::jsonb, 'Mixed cut fruit with chaat masala and lemon, no sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000305', 'Kosambari (Moong Dal Salad)', ARRAY['kosambari', 'koshambari', 'kosumalli', 'moong dal salad']::text[], 100.0, 3.9, 12.1, 4.4, '[{"unit":"katori","grams":120},{"unit":"small katori","grams":80},{"unit":"plate","grams":180}]'::jsonb, 'Soaked moong dal with cucumber, carrot and coconut, 0.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000306', 'Veg Cutlet', ARRAY['vegetable cutlet', 'vegetable chop', 'veg patty', 'veg tikki', 'beetroot cutlet', 'poha cutlet']::text[], 190.0, 3.7, 23.9, 9.1, '[{"unit":"cutlet","grams":60}]'::jsonb, 'Mixed vegetable patty in breadcrumbs, shallow fried in about 1 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000307', 'Hara Bhara Kabab', ARRAY['hara bhara kebab', 'harabhara kabab', 'palak kebab', 'veg kebab', 'veg kabab', 'veg seekh kebab']::text[], 183.0, 5.8, 22.8, 8.1, '[{"unit":"kebab","grams":35},{"unit":"plate (4)","grams":140}]'::jsonb, 'Spinach, peas and potato patty, shallow fried in about 0.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000308', 'Dahi ke Kebab', ARRAY['dahi kebab', 'dahi ke kabab', 'dahi kabab', 'dahi ke sholay', 'curd kebab']::text[], 250.0, 11.6, 13.9, 16.9, '[{"unit":"kebab","grams":40},{"unit":"plate (4)","grams":160}]'::jsonb, 'Soft hung curd patty, shallow fried in about 0.75 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000309', 'Patra (Alu Vadi)', ARRAY['patra', 'alu vadi', 'aluvadi', 'patrode', 'pathrode', 'arbi ke patte', 'colocasia rolls', 'rikwach']::text[], 218.0, 8.4, 25.5, 10.0, '[{"unit":"plate","grams":100},{"unit":"piece","grams":25}]'::jsonb, 'Rolled colocasia leaves with gram flour, sliced and tossed in 1.5 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-00000000030a', 'Kothimbir Vadi (Coriander Cakes)', ARRAY['kothimbir vadi', 'kothimbir wadi', 'coriander vadi', 'kothmir vadi']::text[], 243.0, 8.5, 22.8, 13.4, '[{"unit":"plate","grams":100},{"unit":"piece","grams":25}]'::jsonb, 'Coriander and gram flour cakes, shallow fried in 2 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-00000000030b', 'Muthiya (Gujarati Dumplings)', ARRAY['muthiya', 'muthia', 'doodhi muthia', 'dudhi muthia', 'methi muthia', 'lauki muthia']::text[], 196.0, 6.5, 28.9, 6.4, '[{"unit":"plate","grams":120},{"unit":"piece","grams":20}]'::jsonb, 'Bottle gourd and flour rolls cooked in steam, then tossed in 1 tsp oil per plate', 'recipe'),
  ('019a9000-0000-7000-8000-00000000030c', 'Sev Khamani', ARRAY['sev khamni', 'amiri khaman', 'surti khaman', 'locho', 'surti locho']::text[], 213.0, 7.2, 23.5, 10.7, '[{"unit":"katori","grams":120},{"unit":"plate","grams":180}]'::jsonb, 'Crumbled, tempered chana dal with sev on top, 1.5 tsp oil per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000030d', 'Masala Papad', ARRAY['papad masala', 'masala papadum', 'papad salad']::text[], 159.0, 6.7, 20.6, 5.7, '[{"unit":"papad","grams":45}]'::jsonb, 'One fried papad with chopped onion, tomato and lemon', 'recipe'),
  ('019a9000-0000-7000-8000-00000000030e', 'Poha Chivda / Namkeen Mixture', ARRAY['chivda', 'chiwda', 'poha chivda', 'mixture', 'namkeen mixture', 'madras mixture', 'bombay mix', 'chevda', 'chanachur', 'dalmoth']::text[], 516.0, 10.0, 51.0, 30.8, '[{"unit":"handful","grams":30},{"unit":"katori","grams":50}]'::jsonb, 'Fried flattened rice with peanuts, roasted chana and sev', 'recipe'),
  ('019a9000-0000-7000-8000-00000000030f', 'Bhakarwadi', ARRAY['bakarwadi', 'bhakharwadi', 'bhakarvadi']::text[], 504.0, 10.3, 49.8, 30.2, '[{"unit":"piece","grams":12},{"unit":"handful","grams":36}]'::jsonb, 'Crisp fried spirals with a sweet and spicy coconut filling', 'recipe'),
  ('019a9000-0000-7000-8000-000000000310', 'Shakarpara (Sweet)', ARRAY['shakarpara', 'shakkarpara', 'shankarpali', 'shankarpale', 'khurma']::text[], 477.0, 5.6, 66.6, 21.0, '[{"unit":"handful","grams":30},{"unit":"piece","grams":6}]'::jsonb, 'Sweet flour diamonds, deep fried', 'recipe'),
  ('019a9000-0000-7000-8000-000000000311', 'Khari Biscuit (Puff)', ARRAY['khari', 'khari biscuit', 'puff biscuit', 'fen biscuit']::text[], 523.0, 6.5, 48.1, 33.2, '[{"unit":"piece","grams":15}]'::jsonb, 'Flaky salted bakery biscuit made with a lot of fat', 'recipe');

-- Chutneys and sides
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-000000000312', 'Fruit Raita (Pineapple)', ARRAY['pineapple raita', 'fruit raita', 'mix fruit raita', 'anar raita', 'pomegranate raita']::text[], 69.0, 2.6, 10.3, 2.3, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Curd with pineapple and a spoon of sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000313', 'Imli Chutney (Sweet Tamarind)', ARRAY['imli chutney', 'imli ki chutney', 'saunth', 'sonth', 'tamarind chutney', 'khajur imli chutney', 'meethi chutney', 'sweet chutney']::text[], 209.0, 0.9, 54.0, 0.2, '[{"unit":"tbsp","grams":15},{"unit":"tsp","grams":5}]'::jsonb, 'Tamarind, jaggery and dates cooked thick', 'recipe'),
  ('019a9000-0000-7000-8000-000000000314', 'Lahsun Chutney (Dry Garlic Coconut)', ARRAY['lahsun chutney', 'lahsun ki chutney', 'lasun chutney', 'garlic chutney', 'dry garlic chutney', 'vada pav chutney']::text[], 511.0, 11.5, 28.4, 43.6, '[{"unit":"tbsp","grams":8},{"unit":"tsp","grams":3}]'::jsonb, 'Dry chutney of garlic, dried coconut, peanuts and red chilli', 'recipe'),
  ('019a9000-0000-7000-8000-000000000315', 'Idli Podi (Gunpowder)', ARRAY['idli podi', 'podi', 'gunpowder', 'milagai podi', 'molagapodi', 'karam podi', 'chutney powder', 'chutney pudi', 'paruppu podi']::text[], 402.0, 22.2, 56.3, 12.4, '[{"unit":"tbsp","grams":10},{"unit":"tsp","grams":4}]'::jsonb, 'Roasted dal, sesame and chilli powder, dry', 'recipe'),
  ('019a9000-0000-7000-8000-000000000316', 'Thecha (Green Chilli and Peanut)', ARRAY['thecha', 'mirchi thecha', 'kharda', 'hirvi mirchi thecha']::text[], 339.0, 10.3, 15.9, 28.5, '[{"unit":"tbsp","grams":16},{"unit":"tsp","grams":6}]'::jsonb, 'Pounded green chillies, garlic and peanuts fried in oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000317', 'Schezwan Chutney', ARRAY['schezwan sauce', 'szechuan sauce', 'schezwan', 'chilli garlic chutney']::text[], 223.0, 2.2, 16.9, 17.7, '[{"unit":"tbsp","grams":16},{"unit":"tsp","grams":5}]'::jsonb, 'Red chilli and garlic sauce cooked in oil', 'recipe'),
  ('019a9000-0000-7000-8000-000000000318', 'Aam ki Launji (Sweet Mango Chutney)', ARRAY['aam ki launji', 'launji', 'chunda', 'chhunda', 'mango chutney', 'sweet mango pickle', 'gor keri', 'aam murabba']::text[], 224.0, 0.6, 54.3, 1.2, '[{"unit":"tbsp","grams":18},{"unit":"tsp","grams":6}]'::jsonb, 'Raw mango cooked with sugar and spices', 'recipe'),
  ('019a9000-0000-7000-8000-000000000319', 'Amla Murabba', ARRAY['murabba', 'amla candy', 'gajar murabba', 'apple murabba']::text[], 269.0, 0.4, 69.0, 0.3, '[{"unit":"piece","grams":35}]'::jsonb, 'Gooseberry kept in thick sugar syrup', 'recipe');

-- Sweets
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-00000000031a', 'Rabdi', ARRAY['rabri', 'lachha rabdi', 'malai rabdi', 'sitaphal rabdi']::text[], 234.0, 6.7, 21.9, 13.0, '[{"unit":"small katori","grams":80},{"unit":"katori","grams":120}]'::jsonb, 'Full cream milk boiled down till thick, with sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000031b', 'Basundi', ARRAY['doodhpak', 'kesar basundi', 'sitaphal basundi', 'doodh pak']::text[], 175.0, 4.9, 17.2, 9.5, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Full cream milk boiled down by a third, with sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000031c', 'Makhana Kheer', ARRAY['makhane ki kheer', 'phool makhana kheer', 'makhana payasam']::text[], 138.0, 4.3, 18.0, 5.7, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Fox nuts simmered in milk with sugar and 0.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-00000000031d', 'Sabudana Kheer', ARRAY['sago kheer', 'sabudana payasam', 'javvarisi payasam', 'sago payasam']::text[], 134.0, 3.2, 22.5, 3.7, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Sago pearls simmered in milk with sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000031e', 'Lauki / Gajar ki Kheer', ARRAY['lauki kheer', 'lauki ki kheer', 'gajar kheer', 'gajar ki kheer', 'carrot kheer', 'carrot payasam', 'dudhi kheer']::text[], 109.0, 3.5, 16.1, 3.8, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Grated bottle gourd or carrot simmered in milk with sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000031f', 'Payasam with Jaggery and Coconut Milk', ARRAY['pradhaman', 'ada pradhaman', 'parippu payasam', 'moong dal payasam', 'jaggery payasam', 'gur ki kheer', 'gud ki kheer', 'chana dal payasam']::text[], 182.0, 3.1, 24.5, 8.6, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Moong dal, jaggery and coconut milk with 0.5 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000320', 'Sheer Khurma', ARRAY['sheer korma', 'sheer kurma', 'eid seviyan']::text[], 170.0, 4.6, 20.8, 8.1, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Vermicelli in milk with dates, nuts and 1 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000321', 'Kada Prasad (Atta Halwa)', ARRAY['kada prasad', 'karah prasad', 'kadah prasad', 'atta halwa', 'aate ka halwa', 'atte ka halwa', 'wheat halwa']::text[], 315.0, 2.5, 35.9, 18.4, '[{"unit":"small katori","grams":80},{"unit":"katori","grams":120}]'::jsonb, 'Wheat flour, ghee and sugar in nearly equal parts', 'recipe'),
  ('019a9000-0000-7000-8000-000000000322', 'Lauki Halwa (Dudhi Halwa)', ARRAY['lauki halwa', 'lauki ka halwa', 'dudhi halwa', 'doodhi halwa', 'beetroot halwa', 'kaddu ka halwa', 'kaddu halwa', 'kashi halwa']::text[], 183.0, 3.8, 21.8, 9.4, '[{"unit":"small katori","grams":80},{"unit":"katori","grams":120}]'::jsonb, 'Grated bottle gourd cooked in milk with sugar, khoya and a little ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000323', 'Badam Halwa', ARRAY['almond halwa', 'badam ka halwa', 'kaju halwa']::text[], 486.0, 7.4, 38.4, 35.5, '[{"unit":"small katori","grams":60},{"unit":"tbsp","grams":20}]'::jsonb, 'Ground almonds cooked with sugar and ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000324', 'Sohan Halwa', ARRAY['multani sohan halwa', 'habshi halwa', 'halwa sohan']::text[], 553.0, 4.5, 60.5, 33.4, '[{"unit":"piece","grams":30}]'::jsonb, 'Hard, brittle halwa of flour, sugar, ghee and nuts', 'recipe'),
  ('019a9000-0000-7000-8000-000000000325', 'Bombay Karachi Halwa (Cornflour)', ARRAY['karachi halwa', 'bombay halwa', 'cornflour halwa', 'muscoth halwa', 'tirunelveli halwa']::text[], 397.0, 0.7, 68.3, 14.0, '[{"unit":"piece","grams":30}]'::jsonb, 'Chewy cornflour and sugar halwa with ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000326', 'Atta Ladoo / Pinni', ARRAY['atta ladoo', 'atta laddu', 'pinni', 'punjabi pinni', 'aate ke laddu', 'methi ladoo', 'methi ke laddu', 'alsi ki pinni', 'alsi ladoo']::text[], 512.0, 6.0, 58.1, 29.4, '[{"unit":"ladoo","grams":40}]'::jsonb, 'Roasted wheat flour with ghee, sugar and nuts', 'recipe'),
  ('019a9000-0000-7000-8000-000000000327', 'Gond Ladoo', ARRAY['gond ke laddu', 'gond laddu', 'dink ladoo', 'dinkache ladoo']::text[], 530.0, 5.6, 54.5, 33.2, '[{"unit":"ladoo","grams":35}]'::jsonb, 'Wheat flour, fried edible gum, jaggery, nuts and ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000328', 'Rava Ladoo (Suji)', ARRAY['rava ladoo', 'rava laddu', 'suji ladoo', 'sooji ladoo', 'suji ke laddu']::text[], 429.0, 6.2, 64.5, 16.6, '[{"unit":"ladoo","grams":35}]'::jsonb, 'Roasted semolina with sugar, coconut and ghee', 'recipe'),
  ('019a9000-0000-7000-8000-000000000329', 'Churma Ladoo', ARRAY['churma', 'churma laddu', 'churma na ladwa', 'ladwa']::text[], 518.0, 5.4, 59.1, 29.6, '[{"unit":"ladoo","grams":50}]'::jsonb, 'Crushed fried wheat dough with jaggery and ghee', 'recipe'),
  ('019a9000-0000-7000-8000-00000000032a', 'Til Ladoo (Sesame)', ARRAY['til ladoo', 'til laddu', 'til ke laddu', 'tilgul', 'til gul', 'tilkut', 'til chikki', 'ellu urundai']::text[], 498.0, 9.9, 57.2, 28.4, '[{"unit":"ladoo","grams":20}]'::jsonb, 'Roasted sesame seeds bound with jaggery', 'recipe'),
  ('019a9000-0000-7000-8000-00000000032b', 'Gajak / Rewdi', ARRAY['gajak', 'gajjak', 'rewdi', 'revdi', 'rewari', 'til gajak']::text[], 477.0, 7.6, 65.9, 22.8, '[{"unit":"piece","grams":15},{"unit":"handful","grams":30}]'::jsonb, 'Brittle sesame and jaggery sweet', 'recipe'),
  ('019a9000-0000-7000-8000-00000000032c', 'Dry Fruit Ladoo (Dates, No Sugar)', ARRAY['dry fruit ladoo', 'dates ladoo', 'khajoor ladoo', 'khajur ladoo', 'dry fruit laddu', 'energy balls', 'sugar free ladoo', 'khajoor barfi', 'anjeer barfi']::text[], 426.0, 8.9, 52.5, 23.9, '[{"unit":"ladoo","grams":25}]'::jsonb, 'Dates and nuts pressed together, no added sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000032d', 'Meethi Boondi', ARRAY['meethi boondi', 'sweet boondi', 'nukti', 'nukhti', 'mihidana']::text[], 398.0, 5.9, 61.3, 15.0, '[{"unit":"katori","grams":80},{"unit":"tbsp","grams":12}]'::jsonb, 'Fried gram flour pearls in sugar syrup', 'recipe'),
  ('019a9000-0000-7000-8000-00000000032e', 'Panjiri', ARRAY['panjeeri', 'atta panjiri', 'suji panjiri', 'dhaniya panjiri']::text[], 515.0, 6.2, 57.0, 30.2, '[{"unit":"tbsp","grams":12},{"unit":"small katori","grams":50}]'::jsonb, 'Wheat flour roasted in ghee with sugar, nuts and fox nuts', 'recipe'),
  ('019a9000-0000-7000-8000-00000000032f', 'Gol Papdi (Sukhdi)', ARRAY['sukhdi', 'gol papdi', 'gor papdi', 'gud papdi', 'gur papdi']::text[], 535.0, 4.9, 57.2, 32.6, '[{"unit":"piece","grams":25}]'::jsonb, 'Wheat flour, ghee and jaggery set in a tray', 'recipe'),
  ('019a9000-0000-7000-8000-000000000330', 'Besan Barfi (Mohanthal)', ARRAY['besan barfi', 'besan burfi', 'besan ki barfi', 'mohanthal', 'magaj', 'besan chakki']::text[], 512.0, 8.2, 53.1, 29.9, '[{"unit":"piece","grams":30}]'::jsonb, 'Gram flour roasted in ghee and set with sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000331', 'Coconut Barfi', ARRAY['coconut burfi', 'nariyal barfi', 'nariyal ki barfi', 'kopra pak', 'khopra pak', 'narali vadi', 'thengai burfi']::text[], 376.0, 2.6, 46.6, 21.8, '[{"unit":"piece","grams":30}]'::jsonb, 'Fresh coconut and sugar set in a tray', 'recipe'),
  ('019a9000-0000-7000-8000-000000000332', 'Kalakand (Milk Cake)', ARRAY['kalakand', 'milk cake', 'alwar milk cake', 'ajmeri kalakand', 'doda barfi']::text[], 346.0, 8.4, 36.7, 18.2, '[{"unit":"piece","grams":35}]'::jsonb, 'Milk boiled down to grainy solids with sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000333', 'Cham Cham', ARRAY['chamcham', 'chomchom', 'malai cham cham', 'khirmohan', 'kheer mohan']::text[], 260.0, 8.6, 33.7, 10.6, '[{"unit":"piece","grams":50}]'::jsonb, 'Soft cheese rolls in syrup with khoya on top', 'recipe'),
  ('019a9000-0000-7000-8000-000000000334', 'Chhena Poda (Baked Cheese Cake)', ARRAY['chhena poda', 'chena poda', 'chenna poda', 'chhana poda']::text[], 365.0, 15.6, 29.3, 21.0, '[{"unit":"piece","grams":60}]'::jsonb, 'Fresh cheese baked with sugar till brown', 'recipe'),
  ('019a9000-0000-7000-8000-000000000335', 'Balushahi', ARRAY['badusha', 'badushah', 'balu shahi', 'makhan bada']::text[], 475.0, 4.0, 65.4, 22.3, '[{"unit":"piece","grams":45}]'::jsonb, 'Fried flour rounds dipped in sugar syrup', 'recipe'),
  ('019a9000-0000-7000-8000-000000000336', 'Imarti (Jangri)', ARRAY['imarti', 'jangri', 'amriti', 'emarti', 'jaangiri']::text[], 378.0, 6.4, 58.6, 14.0, '[{"unit":"piece","grams":50}]'::jsonb, 'Fried urad dal rings in sugar syrup', 'recipe'),
  ('019a9000-0000-7000-8000-000000000337', 'Ghevar', ARRAY['ghewar', 'malai ghevar', 'rabdi ghevar', 'mawa ghevar']::text[], 462.0, 3.7, 58.6, 23.8, '[{"unit":"piece","grams":75}]'::jsonb, 'Lacy fried flour cake in syrup with a layer of rabdi', 'recipe'),
  ('019a9000-0000-7000-8000-000000000338', 'Gujiya (Karanji)', ARRAY['gujiya', 'gujia', 'karanji', 'kajjikayalu', 'ghughra', 'nevri', 'mawa gujiya', 'chandrakala']::text[], 464.0, 8.5, 54.5, 24.0, '[{"unit":"gujiya","grams":45}]'::jsonb, 'Fried half-moon pastry filled with khoya, coconut and nuts', 'recipe'),
  ('019a9000-0000-7000-8000-000000000339', 'Modak', ARRAY['ukadiche modak', 'modakam', 'kozhukattai', 'kolukattai', 'kudumulu', 'undrallu', 'patoleo']::text[], 306.0, 2.8, 50.4, 10.9, '[{"unit":"modak","grams":45}]'::jsonb, 'Rice flour dumpling filled with coconut and jaggery, cooked in steam with a little ghee', 'recipe'),
  ('019a9000-0000-7000-8000-00000000033a', 'Khaja', ARRAY['puri khaja', 'silao khaja', 'kakinada kaja', 'madatha kaja', 'kaja', 'chiroti']::text[], 464.0, 4.2, 67.7, 19.7, '[{"unit":"piece","grams":30}]'::jsonb, 'Layered flour pastry fried and dipped in syrup', 'recipe'),
  ('019a9000-0000-7000-8000-00000000033b', 'Thekua', ARRAY['thekuwa', 'khajuria', 'gulgule', 'gulgula', 'meethe gulgule']::text[], 451.0, 6.7, 65.7, 19.0, '[{"unit":"piece","grams":30}]'::jsonb, 'Crisp fried biscuit of wheat flour and jaggery', 'recipe'),
  ('019a9000-0000-7000-8000-00000000033c', 'Adhirasam / Anarsa (Rice and Jaggery)', ARRAY['adhirasam', 'athirasam', 'ariselu', 'arisa pitha', 'anarsa', 'neyyappam', 'unniyappam', 'unni appam']::text[], 432.0, 3.3, 72.2, 14.8, '[{"unit":"piece","grams":30}]'::jsonb, 'Fried rice flour and jaggery cake', 'recipe'),
  ('019a9000-0000-7000-8000-00000000033d', 'Patishapta (Coconut Pitha)', ARRAY['patishapta', 'pitha', 'pithe', 'til pitha', 'puli pithe', 'dudh puli']::text[], 316.0, 3.8, 46.1, 13.7, '[{"unit":"piece","grams":65}]'::jsonb, 'Thin pancake rolled around coconut and jaggery, 0.5 tsp oil', 'recipe'),
  ('019a9000-0000-7000-8000-00000000033e', 'Nankhatai', ARRAY['naan khatai', 'nan khatai', 'khatai', 'ghee biscuit', 'butter biscuit', 'osmania biscuit']::text[], 535.0, 6.0, 63.4, 28.4, '[{"unit":"piece","grams":20}]'::jsonb, 'Crumbly biscuit of flour, sugar and ghee', 'recipe'),
  ('019a9000-0000-7000-8000-00000000033f', 'Petha (Agra)', ARRAY['agra petha', 'petha sweet', 'kesar petha', 'angoori petha']::text[], 298.0, 0.4, 76.7, 0.2, '[{"unit":"piece","grams":25}]'::jsonb, 'Ash gourd pieces cooked in sugar syrup till clear', 'recipe'),
  ('019a9000-0000-7000-8000-000000000340', 'Shahi Tukda (Double ka Meetha)', ARRAY['shahi tukda', 'shahi tukra', 'double ka meetha', 'bread ka meetha']::text[], 291.0, 4.4, 34.3, 15.3, '[{"unit":"plate (2)","grams":120},{"unit":"piece","grams":60}]'::jsonb, 'Bread fried in ghee, soaked in syrup and thick milk', 'recipe'),
  ('019a9000-0000-7000-8000-000000000341', 'Khubani ka Meetha (Apricot)', ARRAY['khubani ka meetha', 'qubani ka meetha', 'khubani', 'qubani']::text[], 180.0, 1.8, 36.8, 4.2, '[{"unit":"small katori","grams":100}]'::jsonb, 'Dried apricots stewed with sugar, served with cream', 'recipe'),
  ('019a9000-0000-7000-8000-000000000342', 'Lapsi (Sweet Broken Wheat)', ARRAY['fada lapsi', 'meethi lapsi', 'lapsi sweet', 'kansar', 'daliya halwa', 'dalia halwa']::text[], 203.0, 2.9, 31.0, 8.1, '[{"unit":"small katori","grams":80},{"unit":"katori","grams":120}]'::jsonb, 'Broken wheat cooked with jaggery and 2 tsp ghee per katori', 'recipe'),
  ('019a9000-0000-7000-8000-000000000343', 'Aamras', ARRAY['aam ras', 'keri no ras', 'mango pulp', 'mango puree', 'aam ka ras']::text[], 78.0, 0.9, 18.9, 0.6, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Mango pulp with a little sugar and milk', 'recipe'),
  ('019a9000-0000-7000-8000-000000000344', 'Fruit Custard', ARRAY['custard', 'custard with fruit', 'fruit cream', 'mango custard']::text[], 98.0, 2.2, 18.5, 2.1, '[{"unit":"katori","grams":150},{"unit":"small katori","grams":100}]'::jsonb, 'Milk custard with cut fruit', 'recipe'),
  ('019a9000-0000-7000-8000-000000000345', 'Falooda', ARRAY['faluda', 'kulfi falooda', 'rose falooda', 'royal falooda']::text[], 130.0, 3.1, 19.4, 4.4, '[{"unit":"glass","grams":250}]'::jsonb, 'Milk, rose syrup, vermicelli and basil seeds with a scoop of ice cream', 'recipe'),
  ('019a9000-0000-7000-8000-000000000346', 'Cake (Plain Sponge)', ARRAY['cake', 'plain cake', 'sponge cake', 'vanilla cake', 'tea cake', 'fruit cake', 'plum cake', 'muffin', 'cupcake', 'mawa cake']::text[], 373.0, 6.4, 51.2, 15.8, '[{"unit":"slice","grams":45},{"unit":"muffin","grams":60}]'::jsonb, 'Flour, sugar, egg and butter cake without icing', 'recipe'),
  ('019a9000-0000-7000-8000-000000000347', 'Cream Pastry', ARRAY['pastry', 'cream cake', 'black forest', 'black forest cake', 'birthday cake', 'pineapple pastry', 'chocolate pastry', 'chocolate cake', 'cream roll']::text[], 321.0, 4.3, 41.9, 15.2, '[{"unit":"piece","grams":90}]'::jsonb, 'Sponge layered with sweet cream', 'recipe'),
  ('019a9000-0000-7000-8000-000000000348', 'Chocolate Brownie', ARRAY['brownie', 'walnut brownie', 'fudge brownie']::text[], 429.0, 6.9, 50.3, 24.8, '[{"unit":"piece","grams":60}]'::jsonb, 'Dense chocolate cake with butter and walnuts', 'recipe'),
  ('019a9000-0000-7000-8000-000000000349', 'Doughnut', ARRAY['donut', 'donuts', 'doughnuts', 'glazed donut', 'chocolate donut']::text[], 426.0, 6.0, 53.1, 21.2, '[{"unit":"doughnut","grams":55}]'::jsonb, 'Fried sweet dough ring with a sugar glaze', 'recipe');

-- Drinks
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-00000000034a', 'Namkeen Lassi (Salted)', ARRAY['namkeen lassi', 'salted lassi', 'salt lassi', 'masala lassi', 'jeera lassi', 'mint lassi', 'pudina lassi']::text[], 33.0, 1.9, 2.5, 1.8, '[{"unit":"glass","grams":250},{"unit":"cup","grams":150}]'::jsonb, 'Curd whisked with water, salt and roasted cumin', 'recipe'),
  ('019a9000-0000-7000-8000-00000000034b', 'Fruit Milkshake (Apple / Papaya / Strawberry)', ARRAY['apple shake', 'papaya shake', 'strawberry shake', 'strawberry milkshake', 'apple milkshake', 'papaya milkshake', 'fruit shake', 'milkshake']::text[], 72.0, 2.3, 11.1, 2.3, '[{"unit":"glass","grams":250},{"unit":"cup","grams":150}]'::jsonb, 'Fruit blended with milk and 2 tsp sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000034c', 'Chikoo Shake', ARRAY['chiku shake', 'chikoo milkshake', 'sapota shake', 'sapota milkshake']::text[], 80.0, 2.3, 12.7, 2.6, '[{"unit":"glass","grams":250},{"unit":"cup","grams":150}]'::jsonb, 'One chikoo blended with milk and 2 tsp sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000034d', 'Khajoor Shake (Dates, No Sugar)', ARRAY['khajoor shake', 'khajur shake', 'dates shake', 'dates milkshake', 'dry fruit shake', 'anjeer shake', 'badam shake']::text[], 101.0, 3.4, 15.2, 3.6, '[{"unit":"glass","grams":250},{"unit":"cup","grams":150}]'::jsonb, 'Dates and almonds blended with milk, no added sugar', 'recipe'),
  ('019a9000-0000-7000-8000-00000000034e', 'Chocolate Milkshake (with Ice Cream)', ARRAY['chocolate shake', 'chocolate milkshake', 'oreo shake', 'kitkat shake', 'thick shake', 'vanilla shake', 'oreo milkshake']::text[], 115.0, 3.2, 15.2, 4.6, '[{"unit":"glass","grams":250},{"unit":"cup","grams":150}]'::jsonb, 'Milk blended with ice cream and chocolate syrup', 'recipe'),
  ('019a9000-0000-7000-8000-00000000034f', 'Hot Chocolate', ARRAY['hot cocoa', 'chocolate milk', 'cocoa milk']::text[], 86.0, 3.5, 12.1, 3.4, '[{"unit":"cup","grams":150},{"unit":"mug","grams":250}]'::jsonb, 'Hot milk with cocoa and 2.5 tsp sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000350', 'Bournvita / Horlicks Milk', ARRAY['bournvita milk', 'horlicks milk', 'boost milk', 'boost', 'complan', 'milk with bournvita', 'milo']::text[], 86.0, 3.5, 10.7, 3.2, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Milk with 2 heaped tsp malt powder, no extra sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000351', 'Ragi Malt (with Milk)', ARRAY['ragi malt', 'ragi java', 'ragi porridge', 'ragi kanji', 'ambali', 'ragi ambali', 'nachni satva', 'koozh']::text[], 70.0, 2.0, 12.1, 1.6, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Ragi flour cooked in milk and water with jaggery', 'recipe'),
  ('019a9000-0000-7000-8000-000000000352', 'Sol Kadhi', ARRAY['solkadhi', 'sol kadi', 'kokum kadhi']::text[], 42.0, 0.5, 0.8, 4.5, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Thin coconut milk with kokum and garlic', 'recipe'),
  ('019a9000-0000-7000-8000-000000000353', 'Kokum / Khus Sharbat (Sweet)', ARRAY['kokum sharbat', 'kokum juice', 'khus sharbat', 'sharbat', 'sherbet', 'squash', 'orange squash', 'rasna', 'tang', 'nannari sarbath']::text[], 47.0, 0.0, 12.2, 0.0, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Fruit or herb syrup in water, 5 tsp sugar per glass', 'recipe'),
  ('019a9000-0000-7000-8000-000000000354', 'Bel Sharbat (Wood Apple)', ARRAY['bel sharbat', 'bael sharbat', 'bel ka sharbat', 'bel juice', 'wood apple juice']::text[], 47.0, 0.4, 11.4, 0.1, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Bel pulp in water with 2 tsp sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000355', 'Gajar Kanji (Fermented)', ARRAY['gajar kanji', 'kanji', 'gajar ki kanji', 'black carrot kanji', 'beetroot kanji']::text[], 13.0, 0.4, 2.2, 0.4, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Carrots left in salted mustard water to sour, no sugar', 'recipe'),
  ('019a9000-0000-7000-8000-000000000356', 'Kashmiri Kahwa', ARRAY['kahwa', 'kehwa', 'qahwa', 'saffron tea', 'sulaimani', 'sulaimani chai']::text[], 17.0, 0.2, 3.0, 0.6, '[{"unit":"cup","grams":150}]'::jsonb, 'Green tea with saffron, almonds and 1 tsp honey, no milk', 'recipe'),
  ('019a9000-0000-7000-8000-000000000357', 'Lemon Tea (1 tsp Sugar)', ARRAY['lemon tea', 'nimbu chai', 'iced tea', 'ice tea', 'black tea with sugar', 'lebu cha']::text[], 12.0, 0.0, 3.2, 0.0, '[{"unit":"cup","grams":150},{"unit":"glass","grams":200}]'::jsonb, 'Black tea with lemon and 1 tsp sugar, no milk', 'recipe'),
  ('019a9000-0000-7000-8000-000000000358', 'Apple Juice', ARRAY['seb ka juice', 'fresh apple juice', 'mixed fruit juice', 'real juice']::text[], 46.0, 0.1, 11.3, 0.1, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Pure juice, no added sugar (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000359', 'Pomegranate Juice (Anar)', ARRAY['anar juice', 'anar ka juice', 'pomegranate juice']::text[], 54.0, 0.2, 13.1, 0.3, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Pure juice, no added sugar (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000035a', 'Pineapple Juice', ARRAY['ananas juice', 'ananas ka juice']::text[], 53.0, 0.4, 12.9, 0.1, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Pure juice, no added sugar (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000035b', 'Watermelon Juice (Tarbooz)', ARRAY['watermelon juice', 'tarbooz juice', 'tarbuj ka juice']::text[], 30.0, 0.6, 7.6, 0.2, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Blended watermelon, no added sugar (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000035c', 'Carrot Juice (Gajar)', ARRAY['carrot juice', 'gajar juice', 'gajar ka juice', 'abc juice', 'beetroot juice', 'carrot beetroot juice', 'vegetable juice']::text[], 40.0, 1.0, 9.3, 0.2, '[{"unit":"glass","grams":200},{"unit":"cup","grams":150}]'::jsonb, 'Pure carrot juice, close to carrot and beetroot juice (USDA FDC)', 'usda_fdc');

-- Fruit and dry fruit
insert into public.foods (id, name, aliases, kcal_per_100g, protein_g_per_100g, carbs_g_per_100g, fat_g_per_100g, portions, assumption, source) values
  ('019a9000-0000-7000-8000-00000000035d', 'Avocado', ARRAY['butter fruit', 'makhanphal', 'guacamole']::text[], 160.0, 2.0, 8.5, 14.7, '[{"unit":"half","grams":75},{"unit":"medium","grams":150}]'::jsonb, 'Flesh only (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000035e', 'Dragon Fruit', ARRAY['pitaya', 'kamalam', 'dragonfruit']::text[], 57.0, 0.4, 15.2, 0.1, '[{"unit":"half","grams":100},{"unit":"medium","grams":200},{"unit":"katori","grams":120}]'::jsonb, 'Flesh only (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000035f', 'Cherries', ARRAY['cherry', 'red cherry']::text[], 63.0, 1.1, 16.0, 0.2, '[{"unit":"katori","grams":120},{"unit":"piece","grams":8}]'::jsonb, 'Without stones (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000360', 'Blueberries', ARRAY['blueberry']::text[], 57.0, 0.7, 14.5, 0.3, '[{"unit":"katori","grams":120},{"unit":"handful","grams":40}]'::jsonb, 'Fresh or frozen, unsweetened (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000361', 'Peach (Aadoo)', ARRAY['peach', 'aadoo', 'aadu', 'adoo']::text[], 39.0, 0.9, 9.5, 0.3, '[{"unit":"medium","grams":150}]'::jsonb, 'Without the stone (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000362', 'Ripe Jackfruit (Kathal)', ARRAY['ripe jackfruit', 'pakka kathal', 'chakka', 'phanas', 'jackfruit']::text[], 95.0, 1.7, 23.3, 0.6, '[{"unit":"piece","grams":20},{"unit":"katori","grams":120}]'::jsonb, 'Yellow ripe pods without seeds (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000363', 'Mulberry (Shahtoot)', ARRAY['mulberry', 'shahtoot', 'shahtut']::text[], 43.0, 1.4, 9.8, 0.4, '[{"unit":"katori","grams":120},{"unit":"handful","grams":40}]'::jsonb, 'Fresh (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000364', 'Fresh Fig (Anjeer)', ARRAY['fresh fig', 'fresh anjeer', 'figs']::text[], 74.0, 0.8, 19.2, 0.3, '[{"unit":"piece","grams":50}]'::jsonb, 'Fresh (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000365', 'Dried Fig (Anjeer)', ARRAY['anjeer', 'dried fig', 'dry anjeer', 'dried figs', 'sukha anjeer']::text[], 249.0, 3.3, 63.9, 0.9, '[{"unit":"piece","grams":15}]'::jsonb, 'Dried (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000366', 'Dried Apricot (Khubani)', ARRAY['dried apricot', 'dry apricot', 'jardalu', 'dried apricots', 'khurmani']::text[], 241.0, 3.4, 62.6, 0.5, '[{"unit":"piece","grams":8},{"unit":"handful","grams":30}]'::jsonb, 'Dried, without stones (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000367', 'Amla (Indian Gooseberry)', ARRAY['amla', 'awla', 'aamla', 'gooseberry', 'nellikai']::text[], 44.0, 0.9, 10.2, 0.6, '[{"unit":"piece","grams":35}]'::jsonb, 'Fresh, without the stone (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000368', 'Ber (Indian Jujube)', ARRAY['ber', 'jujube', 'bor', 'indian plum']::text[], 79.0, 1.2, 20.2, 0.2, '[{"unit":"piece","grams":15},{"unit":"katori","grams":120}]'::jsonb, 'Fresh, without the stone (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-000000000369', 'Star Fruit (Kamrakh)', ARRAY['star fruit', 'kamrakh', 'starfruit', 'carambola']::text[], 31.0, 1.0, 6.7, 0.3, '[{"unit":"medium","grams":90}]'::jsonb, 'Fresh (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000036a', 'Dry Coconut (Copra)', ARRAY['dry coconut', 'sukha nariyal', 'khopra', 'copra', 'desiccated coconut', 'kobbari']::text[], 660.0, 6.9, 23.7, 64.5, '[{"unit":"tbsp","grams":7},{"unit":"piece","grams":20}]'::jsonb, 'Dried, unsweetened (USDA FDC)', 'usda_fdc'),
  ('019a9000-0000-7000-8000-00000000036b', 'Melon Seeds (Magaz)', ARRAY['magaz', 'melon seeds', 'char magaz', 'kharbooja seeds', 'watermelon seeds']::text[], 557.0, 28.3, 15.3, 47.4, '[{"unit":"tbsp","grams":9},{"unit":"handful","grams":28}]'::jsonb, 'Dried, shelled (USDA FDC)', 'usda_fdc');
