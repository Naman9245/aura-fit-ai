"""Builds the verified Indian food catalogue (PRD Food data, p. 20).

Layers, never scraped from other apps:
  1. 120 raw staples from USDA FoodData Central (CC0 public domain).
  2. 206 cooked Indian home & mess dishes worked out by recipe maths from raw
     ingredients, cooked moisture yields and standard household measures
     (1 katori = 150 ml), each carrying its explicit assumption.
  3. 80 packaged Indian fitness staples from public nutrition labels.
  4. ADDED_FOODS: foods added since the seed, worked out the same way.
  5. dish_recipes.py: 348 more, each written as its recipe, its numbers
     worked out from what goes in.
  6. Weekly additions from missed-search counts (N10).

Writes app/assets/foods.json, bundled inside the app for instant offline
search. Run it from the repo root:

    python app/tool/build_food_catalogue.py

The server got the same 406 rows, with the same ids and seq numbers, from
supabase/migrations/20261125200656_seed_foods.sql. That migration is applied
and never changes, so the rows below stay exactly as seeded. A later change
to a food goes in a new migration and in LATER_FIXES, and a new food in
ADDED_FOODS, with the seq the server gives it; foods.json then matches the
server row for row, which CI
checks (supabase/tests/check_catalogue.py).
"""

from __future__ import annotations

import json
from pathlib import Path

import dish_recipes

ROOT = Path(__file__).resolve().parents[2]
JSON_OUT = ROOT / "app" / "assets" / "foods.json"


def p(unit: str, grams: float) -> dict[str, object]:
    return {"unit": unit, "grams": grams}


KATORI = [p("katori", 150), p("small katori", 100), p("bowl", 250)]
DRY_SABZI = [p("katori", 120), p("small katori", 80), p("plate", 180)]
GRAVY = [p("katori", 150), p("bowl", 250)]
RICE_BOWL = [p("katori", 150), p("plate", 250), p("bowl", 200)]
RAW_GRAIN = [p("katori", 100), p("tbsp", 15), p("cup", 150)]
RAW_VEG = [p("medium", 100), p("katori chopped", 100), p("cup", 120)]
FRUIT_STD = [p("medium", 120), p("katori", 120)]
NUT_STD = [p("handful", 28), p("tbsp", 10), p("piece", 1.2)]
LIQUID = [p("glass", 200), p("cup", 150), p("tbsp", 15)]
OIL_PORTIONS = [p("tsp", 4.5), p("tbsp", 13.5)]


# Tuple: (name, aliases, kcal, protein, carbs, fat, portions, assumption, source)
RAW_STAPLES: list[tuple] = [
    # Flours, grains & millets (24)
    ("Whole Wheat Atta (Raw)", ["gehu ka atta", "wheat flour", "chapati atta"], 340, 12.1, 71.2, 1.7, RAW_GRAIN, "Raw whole wheat flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Refined Wheat Flour (Maida)", ["maida", "all purpose flour"], 364, 10.3, 76.3, 1.0, RAW_GRAIN, "Raw refined wheat flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Semolina (Suji / Rava)", ["suji", "sooji", "rava", "semolina"], 360, 12.7, 72.8, 1.1, RAW_GRAIN, "Raw semolina per 100 g (USDA FDC)", "usda_fdc"),
    ("Besan (Chickpea Flour)", ["besan", "gram flour", "chana atta"], 387, 22.4, 57.8, 6.7, RAW_GRAIN, "Raw chickpea flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Ragi Flour (Finger Millet)", ["ragi atta", "nachni", "kelvaragu"], 336, 7.3, 72.0, 1.5, RAW_GRAIN, "Raw finger millet flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Jowar Flour (Sorghum)", ["jowar atta", "cholam", "jolada"], 349, 10.4, 72.6, 1.9, RAW_GRAIN, "Raw sorghum flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Bajra Flour (Pearl Millet)", ["bajra atta", "kambu", "sajje"], 361, 11.6, 67.5, 5.0, RAW_GRAIN, "Raw pearl millet flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Makki ka Atta (Cornmeal)", ["makki atta", "maize flour", "corn flour yellow"], 362, 8.1, 76.9, 3.6, RAW_GRAIN, "Raw yellow cornmeal per 100 g (USDA FDC)", "usda_fdc"),
    ("Rice Flour (Chawal ka Atta)", ["chawal ka atta", "akki hittu", "arisi mavu"], 366, 6.0, 80.1, 1.4, RAW_GRAIN, "Raw white rice flour per 100 g (USDA FDC)", "usda_fdc"),
    ("White Basmati Rice (Raw)", ["chawal raw", "basmati raw", "kacha chawal"], 365, 7.1, 80.0, 0.7, RAW_GRAIN, "Raw white rice per 100 g (USDA FDC)", "usda_fdc"),
    ("Brown Rice (Raw)", ["brown chawal raw", "unpolished rice"], 367, 7.5, 76.2, 2.9, RAW_GRAIN, "Raw brown rice per 100 g (USDA FDC)", "usda_fdc"),
    ("Sona Masoori Rice (Raw)", ["sona masuri", "raw rice", "arisi"], 360, 6.8, 79.5, 0.6, RAW_GRAIN, "Raw medium-grain white rice per 100 g (USDA FDC)", "usda_fdc"),
    ("Parboiled Rice (Ukda / Idli Rice)", ["ukda chawal", "matta rice raw", "idli arisi"], 368, 7.5, 80.4, 0.8, RAW_GRAIN, "Raw parboiled rice per 100 g (USDA FDC)", "usda_fdc"),
    ("Rolled Oats (Raw)", ["oats", "jai", "oatmeal dry"], 379, 13.2, 67.7, 6.5, [p("cup", 80), p("katori", 50), p("tbsp", 10)], "Dry rolled oats per 100 g (USDA FDC)", "usda_fdc"),
    ("Poha / Flattened Rice (Dry)", ["kacha poha", "aval", "chira", "atukulu"], 358, 6.6, 77.3, 1.2, [p("katori", 50), p("cup", 70)], "Dry rice flakes per 100 g (USDA FDC)", "usda_fdc"),
    ("Murmura / Puffed Rice", ["murmura", "kurmura", "muri", "pori"], 382, 7.5, 85.0, 0.5, [p("katori", 25), p("bowl", 40)], "Dry puffed rice per 100 g (USDA FDC)", "usda_fdc"),
    ("Sabudana / Tapioca Pearls (Dry)", ["sabudana", "sago", "javvarisi"], 358, 0.2, 88.7, 0.0, [p("katori", 80), p("tbsp", 15)], "Dry tapioca pearls per 100 g (USDA FDC)", "usda_fdc"),
    ("Daliya / Broken Wheat (Raw)", ["dalia", "lapsi", "cracked wheat"], 342, 12.3, 72.0, 1.8, RAW_GRAIN, "Dry cracked wheat per 100 g (USDA FDC)", "usda_fdc"),
    ("Quinoa (Raw)", ["quinoa dry"], 368, 14.1, 64.2, 6.1, RAW_GRAIN, "Uncooked quinoa per 100 g (USDA FDC)", "usda_fdc"),
    ("Sattu (Roasted Gram Flour)", ["sattu", "chana sattu", "roasted bengal gram flour"], 378, 20.6, 61.5, 5.2, [p("tbsp", 15), p("scoop", 30), p("katori", 80)], "Dry roasted Bengal gram flour per 100 g (USDA FDC)", "usda_fdc"),
    ("Vermicelli / Semiya (Dry)", ["sewai", "seviyan", "semiya raw"], 358, 11.5, 74.7, 1.2, RAW_GRAIN, "Dry wheat vermicelli per 100 g (USDA FDC)", "usda_fdc"),
    ("Foxtail Millet / Kangni (Raw)", ["kangni", "thinai", "korralu"], 351, 11.2, 63.2, 4.0, RAW_GRAIN, "Raw foxtail millet per 100 g (USDA FDC)", "usda_fdc"),
    ("Barnyard Millet / Samak (Raw)", ["samak chawal", "sama", "vrat ke chawal"], 342, 6.2, 65.5, 2.2, RAW_GRAIN, "Raw barnyard millet per 100 g (USDA FDC)", "usda_fdc"),
    ("Buckwheat Flour / Kuttu ka Atta", ["kuttu atta", "buckwheat"], 335, 12.6, 70.6, 3.1, RAW_GRAIN, "Whole-groat buckwheat flour per 100 g (USDA FDC)", "usda_fdc"),

    # Pulses, lentils & legumes raw (16)
    ("Toor / Arhar Dal (Raw)", ["toor dal raw", "arhar", "tuvar", "pigeon pea"], 343, 21.7, 62.8, 1.5, RAW_GRAIN, "Dry split pigeon peas per 100 g (USDA FDC)", "usda_fdc"),
    ("Yellow Moong Dal (Raw)", ["dhuli moong", "split mung bean", "pesara pappu"], 348, 24.5, 59.9, 1.2, RAW_GRAIN, "Dry split mung beans per 100 g (USDA FDC)", "usda_fdc"),
    ("Whole Green Moong (Raw)", ["sabut moong", "green gram", "hare moong"], 347, 23.9, 62.6, 1.2, RAW_GRAIN, "Dry mung beans per 100 g (USDA FDC)", "usda_fdc"),
    ("Moong Sprouts (Raw)", ["ankurit moong", "mung sprouts", "sprouted moong"], 30, 3.0, 5.9, 0.2, [p("katori", 80), p("bowl", 120)], "Raw sprouted mung beans per 100 g (USDA FDC)", "usda_fdc"),
    ("Masoor Dal (Red Lentils, Raw)", ["lal masoor", "red lentil"], 352, 24.6, 63.4, 1.1, RAW_GRAIN, "Dry red lentils per 100 g (USDA FDC)", "usda_fdc"),
    ("Whole Masoor (Brown Lentils, Raw)", ["sabut masoor", "kali masoor"], 353, 25.8, 60.1, 1.1, RAW_GRAIN, "Dry whole lentils per 100 g (USDA FDC)", "usda_fdc"),
    ("Urad Dal Split (Raw)", ["dhuli urad", "ulundu", "black gram split"], 341, 25.2, 59.0, 1.6, RAW_GRAIN, "Dry split black gram per 100 g (USDA FDC)", "usda_fdc"),
    ("Whole Black Urad (Sabut Urad, Raw)", ["sabut urad", "kali dal raw"], 341, 25.0, 58.9, 1.6, RAW_GRAIN, "Dry whole black gram per 100 g (USDA FDC)", "usda_fdc"),
    ("Chana Dal (Split Bengal Gram, Raw)", ["chana dal raw", "kadala parippu"], 364, 21.5, 61.0, 5.3, RAW_GRAIN, "Dry split chickpeas per 100 g (USDA FDC)", "usda_fdc"),
    ("Kabuli Chana / Chickpeas (Raw)", ["safed chana", "garbanzo", "chole raw"], 378, 20.5, 63.0, 6.0, RAW_GRAIN, "Dry chickpeas per 100 g (USDA FDC)", "usda_fdc"),
    ("Kala Chana / Black Chickpeas (Raw)", ["desi chana", "brown chana", "kadala"], 360, 20.0, 60.7, 5.1, RAW_GRAIN, "Dry brown chickpeas per 100 g (USDA FDC)", "usda_fdc"),
    ("Rajma / Red Kidney Beans (Raw)", ["rajma raw", "kidney beans"], 333, 23.6, 60.0, 0.8, RAW_GRAIN, "Dry red kidney beans per 100 g (USDA FDC)", "usda_fdc"),
    ("Lobia / Black-Eyed Peas (Raw)", ["chawli", "rongi", "karamani"], 336, 23.5, 60.0, 1.3, RAW_GRAIN, "Dry cowpeas per 100 g (USDA FDC)", "usda_fdc"),
    ("Moth Beans / Matki (Raw)", ["matki", "moth dal"], 343, 22.9, 61.5, 1.6, RAW_GRAIN, "Dry moth beans per 100 g (USDA FDC)", "usda_fdc"),
    ("Soybean Whole (Raw)", ["soya bean dry", "bhatmas"], 446, 36.5, 30.2, 19.9, RAW_GRAIN, "Dry mature soybeans per 100 g (USDA FDC)", "usda_fdc"),
    ("Green Peas / Matar (Raw)", ["hara matar", "fresh peas"], 81, 5.4, 14.5, 0.4, [p("katori", 100), p("tbsp", 15)], "Raw green peas per 100 g (USDA FDC)", "usda_fdc"),

    # Dairy, eggs, meat & fish raw (22)
    ("Paneer (Fresh Cow Milk)", ["cottage cheese indian", "chhena paneer"], 265, 18.3, 3.4, 20.8, [p("cube", 15), p("katori cubes", 100), p("slice", 50)], "Fresh Indian paneer per 100 g (USDA FDC)", "usda_fdc"),
    ("Low-Fat Paneer (Toned Milk)", ["lite paneer", "skim paneer"], 178, 22.0, 4.5, 8.0, [p("katori cubes", 100), p("slice", 50)], "Low-fat paneer per 100 g (USDA FDC)", "usda_fdc"),
    ("Firm Tofu (Raw)", ["soya paneer", "bean curd", "tofu"], 144, 15.8, 2.8, 8.7, [p("katori cubes", 100), p("slice", 50)], "Firm calcium-set tofu per 100 g (USDA FDC)", "usda_fdc"),
    ("Whole Cow Milk", ["gai ka doodh", "cow milk"], 61, 3.2, 4.8, 3.3, LIQUID, "Fluid whole cow milk, 3.25% fat per 100 g (USDA FDC)", "usda_fdc"),
    ("Buffalo Milk", ["bhains ka doodh", "full fat doodh"], 97, 3.8, 5.2, 6.9, LIQUID, "Fluid buffalo milk per 100 g (USDA FDC)", "usda_fdc"),
    ("Skimmed Milk", ["double toned milk", "fat free doodh"], 34, 3.4, 5.0, 0.1, LIQUID, "Nonfat fluid milk per 100 g (USDA FDC)", "usda_fdc"),
    ("Plain Curd / Dahi (Home Set)", ["dahi", "curd", "thayir", "mosaru", "doi"], 61, 3.5, 4.7, 3.3, [p("katori", 150), p("small katori", 100), p("tbsp", 15)], "Plain whole-milk yogurt per 100 g (USDA FDC)", "usda_fdc"),
    ("Low-Fat Curd / Dahi", ["toned dahi", "low fat yogurt"], 46, 4.3, 5.2, 1.0, [p("katori", 150), p("small katori", 100)], "Low-fat plain yogurt per 100 g (USDA FDC)", "usda_fdc"),
    ("Hung Curd / Chakka", ["chakka dahi", "strained curd"], 97, 9.0, 4.0, 5.0, [p("katori", 100), p("tbsp", 20)], "Strained plain yogurt per 100 g (USDA FDC)", "usda_fdc"),
    ("Plain Buttermilk / Chaas", ["chaas", "mattha", "moru", "majjige"], 22, 1.5, 2.2, 0.8, [p("glass", 200), p("cup", 150)], "Diluted plain cultured buttermilk per 100 g (USDA FDC)", "usda_fdc"),
    ("Whole Egg (Raw)", ["kacha anda", "muttai", "dim"], 143, 12.6, 0.7, 9.5, [p("egg", 50)], "Raw whole chicken egg per 100 g (USDA FDC)", "usda_fdc"),
    ("Egg White (Raw)", ["anda safedi", "egg albumin"], 52, 10.9, 0.7, 0.2, [p("egg white", 33)], "Raw chicken egg white per 100 g (USDA FDC)", "usda_fdc"),
    ("Egg Yolk (Raw)", ["anda zardi", "yellow of egg"], 322, 15.9, 3.6, 26.5, [p("egg yolk", 17)], "Raw chicken egg yolk per 100 g (USDA FDC)", "usda_fdc"),
    ("Chicken Breast Boneless (Raw)", ["murga breast", "lean chicken raw"], 120, 22.5, 0.0, 2.6, [p("breast", 150), p("katori cubes", 120)], "Raw skinless chicken breast per 100 g (USDA FDC)", "usda_fdc"),
    ("Chicken Thigh Skinless (Raw)", ["chicken leg boneless", "murga thigh"], 121, 19.7, 0.0, 4.1, [p("piece", 100)], "Raw skinless chicken thigh per 100 g (USDA FDC)", "usda_fdc"),
    ("Goat Meat / Mutton Lean (Raw)", ["mutton raw", "bakra meat", "gosht"], 109, 20.6, 0.0, 2.3, [p("katori", 120), p("piece", 50)], "Raw lean goat meat per 100 g (USDA FDC)", "usda_fdc"),
    ("Rohu / Carp Fish (Raw)", ["rohu machli", "katla", "rui maach"], 97, 17.0, 0.0, 2.7, [p("piece", 80), p("fillet", 120)], "Raw freshwater carp per 100 g (USDA FDC)", "usda_fdc"),
    ("Surmai / King Mackerel (Raw)", ["seer fish", "vanjaram", "neymeen"], 105, 19.0, 0.0, 2.6, [p("steak", 100)], "Raw king mackerel per 100 g (USDA FDC)", "usda_fdc"),
    ("Pomfret Fish (Raw)", ["paplet", "avoli", "vaval"], 96, 18.5, 0.0, 2.0, [p("medium", 120)], "Raw white pomfret per 100 g (USDA FDC)", "usda_fdc"),
    ("Prawns / Shrimp (Raw)", ["jhinga", "chingri", "eral"], 85, 20.1, 0.0, 0.5, [p("katori", 100)], "Raw peeled shrimp per 100 g (USDA FDC)", "usda_fdc"),
    ("Pure Ghee (Clarified Butter)", ["desi ghee", "cow ghee", "tup", "nei"], 900, 0.0, 0.0, 99.8, OIL_PORTIONS, "Clarified butter per 100 g (USDA FDC)", "usda_fdc"),
    ("Cooking Oil (Mustard / Groundnut / Sunflower)", ["sarson tel", "singdana tel", "refined oil", "coconut oil", "olive oil"], 884, 0.0, 0.0, 100.0, OIL_PORTIONS, "Pure vegetable oil per 100 g (USDA FDC)", "usda_fdc"),

    # Vegetables raw (26)
    ("Potato (Aloo, Raw)", ["aloo", "batata", "urulaikizhangu"], 77, 2.0, 17.5, 0.1, [p("medium", 120), p("small", 80)], "Raw potato flesh per 100 g (USDA FDC)", "usda_fdc"),
    ("Sweet Potato (Shakarkandi, Boiled/Raw)", ["shakarkand", "ratalu"], 86, 1.6, 20.1, 0.1, [p("medium", 130), p("katori", 120)], "Sweet potato per 100 g (USDA FDC)", "usda_fdc"),
    ("Onion (Pyaz, Raw)", ["pyaaz", "kanda", "vengayam"], 40, 1.1, 9.3, 0.1, [p("medium", 80), p("ring serving", 40)], "Raw onion per 100 g (USDA FDC)", "usda_fdc"),
    ("Tomato (Tamatar, Raw)", ["tamatar", "thakkali"], 18, 0.9, 3.9, 0.2, [p("medium", 90), p("katori", 100)], "Raw red tomato per 100 g (USDA FDC)", "usda_fdc"),
    ("Cucumber (Kheera, Raw)", ["kheera", "kakdi", "vellari"], 15, 0.7, 3.6, 0.1, [p("medium", 150), p("plate slices", 120)], "Raw cucumber per 100 g (USDA FDC)", "usda_fdc"),
    ("Carrot (Gajar, Raw)", ["gajar", "carrot"], 41, 0.9, 9.6, 0.2, [p("medium", 70), p("katori", 100)], "Raw carrot per 100 g (USDA FDC)", "usda_fdc"),
    ("Beetroot (Chukandar, Raw)", ["chukandar", "beet"], 43, 1.6, 9.6, 0.2, [p("medium", 80), p("katori", 100)], "Raw beetroot per 100 g (USDA FDC)", "usda_fdc"),
    ("Radish (Mooli, Raw)", ["mooli", "mullangi"], 16, 0.7, 3.4, 0.1, [p("medium", 100)], "Raw white radish per 100 g (USDA FDC)", "usda_fdc"),
    ("Spinach (Palak, Raw)", ["palak", "keerai"], 23, 2.9, 3.6, 0.4, [p("bunch", 200), p("cup", 30)], "Raw spinach leaves per 100 g (USDA FDC)", "usda_fdc"),
    ("Fenugreek Leaves (Methi, Raw)", ["methi bhaji", "vendhaya keerai"], 49, 4.4, 6.0, 0.9, [p("cup", 40), p("bunch", 150)], "Raw fenugreek leaves per 100 g (USDA FDC)", "usda_fdc"),
    ("Cauliflower (Phool Gobhi, Raw)", ["gobhi", "gobi"], 25, 1.9, 5.0, 0.3, RAW_VEG, "Raw cauliflower florets per 100 g (USDA FDC)", "usda_fdc"),
    ("Cabbage (Patta Gobhi, Raw)", ["band gobhi", "kobi", "muttaikose"], 25, 1.3, 5.8, 0.1, RAW_VEG, "Raw green cabbage per 100 g (USDA FDC)", "usda_fdc"),
    ("Broccoli (Raw)", ["hari gobhi", "broccoli"], 34, 2.8, 6.6, 0.4, RAW_VEG, "Raw broccoli florets per 100 g (USDA FDC)", "usda_fdc"),
    ("Okra / Ladyfinger (Bhindi, Raw)", ["bhindi", "vendakkai", "bhendi"], 33, 1.9, 7.5, 0.2, RAW_VEG, "Raw okra per 100 g (USDA FDC)", "usda_fdc"),
    ("Eggplant / Brinjal (Baingan, Raw)", ["baingan", "kathirikai", "ringan"], 25, 1.0, 5.9, 0.2, RAW_VEG, "Raw eggplant per 100 g (USDA FDC)", "usda_fdc"),
    ("Bottle Gourd (Lauki / Dudhi, Raw)", ["lauki", "ghiya", "dudhi", "sorakkai"], 14, 0.6, 3.4, 0.0, RAW_VEG, "Raw bottle gourd per 100 g (USDA FDC)", "usda_fdc"),
    ("Ridge Gourd (Turai / Tori, Raw)", ["tori", "turai", "dodka", "peerkangai"], 20, 1.2, 4.4, 0.2, RAW_VEG, "Raw ridge gourd per 100 g (USDA FDC)", "usda_fdc"),
    ("Bitter Gourd (Karela, Raw)", ["karela", "pavakkai", "karle"], 17, 1.0, 3.7, 0.2, RAW_VEG, "Raw bitter gourd per 100 g (USDA FDC)", "usda_fdc"),
    ("Capsicum / Bell Pepper (Shimla Mirch)", ["shimla mirch", "capsicum"], 26, 1.0, 6.0, 0.3, RAW_VEG, "Raw bell pepper per 100 g (USDA FDC)", "usda_fdc"),
    ("French Beans (Farasbi, Raw)", ["beans", "haricot beans", "farasbi"], 31, 1.8, 7.0, 0.2, RAW_VEG, "Raw snap green beans per 100 g (USDA FDC)", "usda_fdc"),
    ("Button Mushroom (Raw)", ["khumb", "mushroom"], 22, 3.1, 3.3, 0.3, [p("pack", 200), p("katori", 80)], "Raw white mushrooms per 100 g (USDA FDC)", "usda_fdc"),
    ("Sweet Corn Kernels (Boiled)", ["makai", "bhutta", "corn"], 96, 3.4, 21.0, 1.5, [p("katori", 120), p("cob", 100)], "Boiled yellow sweet corn per 100 g (USDA FDC)", "usda_fdc"),
    ("Pumpkin / Kaddu (Raw)", ["kaddu", "sitaphal sabzi", "mathan"], 26, 1.0, 6.5, 0.1, RAW_VEG, "Raw pumpkin per 100 g (USDA FDC)", "usda_fdc"),
    ("Drumstick (Sahjan / Murungakkai)", ["sahjan", "shevga", "drumstick"], 37, 2.1, 8.5, 0.2, [p("piece", 50)], "Raw drumstick pods per 100 g (USDA FDC)", "usda_fdc"),
    ("Raw Banana / Plantain (Kacha Kela)", ["kacha kela", "vazhakkai"], 122, 1.3, 31.9, 0.4, [p("medium", 120)], "Raw green plantain per 100 g (USDA FDC)", "usda_fdc"),
    ("Lemon (Nimbu)", ["nimbu", "lime"], 29, 1.1, 9.3, 0.3, [p("medium", 40), p("tbsp juice", 15)], "Raw lemon per 100 g (USDA FDC)", "usda_fdc"),

    # Fruits, nuts, seeds & sweeteners (32)
    ("Banana (Kela, Ripe)", ["kela", "vazhaipazham", "banana"], 89, 1.1, 22.8, 0.3, [p("medium", 118), p("small elaichi", 60)], "Raw ripe banana per 100 g (USDA FDC)", "usda_fdc"),
    ("Apple (Seb)", ["seb", "apple"], 52, 0.3, 13.8, 0.2, [p("medium", 160), p("katori diced", 110)], "Raw apple with skin per 100 g (USDA FDC)", "usda_fdc"),
    ("Papaya (Papita, Ripe)", ["papita", "pappali"], 43, 0.5, 10.8, 0.3, [p("katori cubes", 140), p("plate", 220)], "Raw papaya per 100 g (USDA FDC)", "usda_fdc"),
    ("Mango (Aam, Ripe)", ["aam", "alphonso", "banganapalli"], 60, 0.8, 15.0, 0.4, [p("medium", 180), p("katori cubes", 140)], "Raw mango flesh per 100 g (USDA FDC)", "usda_fdc"),
    ("Guava (Amrood)", ["amrood", "peru", "koyya"], 68, 2.6, 14.3, 1.0, [p("medium", 120)], "Raw common guava per 100 g (USDA FDC)", "usda_fdc"),
    ("Pomegranate (Anar)", ["anar", "dalimb", "madulai"], 83, 1.7, 18.7, 1.2, [p("katori seeds", 120)], "Raw pomegranate arils per 100 g (USDA FDC)", "usda_fdc"),
    ("Orange / Mosambi (Santra)", ["santra", "mosambi", "sweet lime", "kinnow"], 47, 0.9, 11.8, 0.1, [p("medium", 130)], "Raw orange per 100 g (USDA FDC)", "usda_fdc"),
    ("Watermelon (Tarbooz)", ["tarbooz", "kalingad", "watermelon"], 30, 0.6, 7.6, 0.2, [p("katori cubes", 150), p("bowl", 250)], "Raw watermelon per 100 g (USDA FDC)", "usda_fdc"),
    ("Muskmelon (Kharbooja)", ["kharbooja", "cantaloupe"], 34, 0.8, 8.2, 0.2, [p("katori cubes", 150)], "Raw cantaloupe per 100 g (USDA FDC)", "usda_fdc"),
    ("Grapes (Angoor)", ["angoor", "draksha"], 69, 0.7, 18.1, 0.2, [p("katori", 120)], "Raw grapes per 100 g (USDA FDC)", "usda_fdc"),
    ("Sapodilla (Chikoo)", ["chikoo", "sapota"], 83, 0.4, 20.0, 1.1, [p("medium", 85)], "Raw sapodilla per 100 g (USDA FDC)", "usda_fdc"),
    ("Pineapple (Ananas)", ["ananas", "pineapple"], 50, 0.5, 13.1, 0.1, [p("katori cubes", 140)], "Raw pineapple per 100 g (USDA FDC)", "usda_fdc"),
    ("Pear (Nashpati)", ["nashpati", "pear"], 57, 0.4, 15.2, 0.1, [p("medium", 160)], "Raw pear per 100 g (USDA FDC)", "usda_fdc"),
    ("Dates (Khajoor)", ["khajoor", "kimia dates", "medjool"], 282, 2.5, 75.0, 0.4, [p("piece", 8)], "Deglet/pitted dates per 100 g (USDA FDC)", "usda_fdc"),
    ("Raisins (Kishmish)", ["kishmish", "manuka"], 299, 3.1, 79.2, 0.5, [p("tbsp", 10), p("handful", 25)], "Seedless raisins per 100 g (USDA FDC)", "usda_fdc"),
    ("Almonds (Badam)", ["badam", "almonds"], 579, 21.2, 21.6, 49.9, [p("almond", 1.2), p("handful", 28)], "Whole raw almonds per 100 g (USDA FDC)", "usda_fdc"),
    ("Walnuts (Akhrot)", ["akhrot", "walnut"], 654, 15.2, 13.7, 65.2, [p("half", 2.5), p("handful", 28)], "English walnuts per 100 g (USDA FDC)", "usda_fdc"),
    ("Cashews (Kaju)", ["kaju", "cashew nut"], 553, 18.2, 30.2, 43.9, [p("cashew", 1.5), p("handful", 28)], "Raw cashews per 100 g (USDA FDC)", "usda_fdc"),
    ("Pistachios (Pista)", ["pista", "pistachio"], 560, 20.2, 27.2, 45.3, [p("handful", 28), p("tbsp", 10)], "Raw pistachios per 100 g (USDA FDC)", "usda_fdc"),
    ("Peanuts (Moongphali, Raw / Roasted)", ["moongphali", "singdana", "verkadalai", "groundnut"], 567, 25.8, 16.1, 49.2, [p("handful", 28), p("katori", 60), p("tbsp", 10)], "Dry roasted peanuts without oil per 100 g (USDA FDC)", "usda_fdc"),
    ("Roasted Chana (Bhuna Chana)", ["bhuna chana", "futana", "pottukadalai"], 369, 20.8, 60.0, 5.4, [p("handful", 30), p("katori", 60)], "Dry roasted chickpeas per 100 g (USDA FDC)", "usda_fdc"),
    ("Makhana / Fox Nuts (Plain Popped)", ["phool makhana", "lotus seeds"], 347, 9.7, 76.9, 0.1, [p("katori", 20), p("bowl", 35)], "Dried popped lotus seeds per 100 g (USDA FDC)", "usda_fdc"),
    ("Flax Seeds (Alsi)", ["alsi", "jawas", "flaxseed"], 534, 18.3, 28.9, 42.2, [p("tbsp", 10), p("tsp", 3.5)], "Whole flaxseed per 100 g (USDA FDC)", "usda_fdc"),
    ("Chia Seeds", ["chia", "sabja"], 486, 16.5, 42.1, 30.7, [p("tbsp", 12), p("tsp", 4)], "Dried chia seeds per 100 g (USDA FDC)", "usda_fdc"),
    ("Pumpkin Seeds (Pepitas)", ["kaddu ke beej", "pumpkin seeds"], 559, 30.2, 10.7, 49.1, [p("tbsp", 10), p("handful", 28)], "Dried pumpkin seed kernels per 100 g (USDA FDC)", "usda_fdc"),
    ("Sunflower Seeds", ["surajmukhi ke beej", "sunflower seeds"], 584, 20.8, 20.0, 51.5, [p("tbsp", 10), p("handful", 28)], "Dried sunflower seed kernels per 100 g (USDA FDC)", "usda_fdc"),
    ("Sesame Seeds (Til)", ["safed til", "kala til", "ellu"], 573, 17.7, 23.5, 49.7, [p("tbsp", 9), p("tsp", 3)], "Whole dried sesame seeds per 100 g (USDA FDC)", "usda_fdc"),
    ("Fresh Coconut Meat (Nariyal)", ["geela nariyal", "thengai", "khobra"], 354, 3.3, 15.2, 33.5, [p("piece", 25), p("tbsp grated", 10)], "Raw coconut meat per 100 g (USDA FDC)", "usda_fdc"),
    ("White Sugar (Cheeni)", ["cheeni", "shakkar", "sakkarai"], 387, 0.0, 100.0, 0.0, [p("tsp", 4), p("tbsp", 12)], "Granulated sugar per 100 g (USDA FDC)", "usda_fdc"),
    ("Jaggery (Gur / Gud)", ["gud", "gur", "vellam", "bellam"], 383, 0.4, 98.0, 0.1, [p("piece", 10), p("tbsp", 12)], "Cane jaggery per 100 g (USDA FDC)", "usda_fdc"),
    ("Honey (Shahad)", ["shahad", "madhu"], 304, 0.3, 82.4, 0.0, [p("tsp", 7), p("tbsp", 21)], "Pure honey per 100 g (USDA FDC)", "usda_fdc"),
    ("Unsweetened Cocoa Powder", ["cocoa powder", "koko"], 228, 19.6, 57.9, 13.7, [p("tbsp", 5), p("tsp", 2)], "Dry unsweetened cocoa per 100 g (USDA FDC)", "usda_fdc"),
]


COOKED_DISHES: list[tuple] = [
    # Indian Breads (26)
    ("Phulka / Plain Roti", ["roti", "chapati", "fulka", "gehu ki roti", "poli"], 242, 8.6, 50.6, 1.2, [p("piece", 40), p("small phulka", 30), p("large roti", 50)], "28 g whole wheat atta cooked into 40 g dry phulka, no ghee", "recipe"),
    ("Chapati with Ghee", ["ghee roti", "buttered chapati", "chupdi roti"], 298, 7.9, 46.8, 8.8, [p("piece", 44), p("small", 34)], "28 g wheat atta + 3.5 g ghee per 44 g chapati", "recipe"),
    ("Tandoori Roti (Plain)", ["tandoori roti", "clay oven roti"], 265, 8.8, 54.0, 1.6, [p("piece", 65)], "48 g whole wheat dough baked in tandoor, no butter", "recipe"),
    ("Butter Tandoori Roti", ["butter roti"], 305, 8.2, 50.5, 7.5, [p("piece", 70)], "Tandoori roti brushed with 4 g butter", "recipe"),
    ("Rumali Roti", ["roomali roti", "thin handkerchief roti"], 278, 8.4, 57.5, 1.8, [p("piece", 65)], "50 g atta-maida blend cooked thin, no butter", "recipe"),
    ("Bajra Roti / Bhakri", ["bajre ki roti", "pearl millet roti", "kambu roti"], 248, 8.0, 46.5, 3.5, [p("piece", 60)], "42 g bajra flour cooked dry into 60 g bhakri, no ghee", "recipe"),
    ("Jowar Bhakri / Roti", ["jowar ki roti", "jolada rotti", "bhakri"], 238, 7.1, 49.5, 1.3, [p("piece", 65)], "45 g jowar flour cooked dry into 65 g bhakri, no ghee", "recipe"),
    ("Ragi Roti", ["nachni bhakri", "ragi rotti"], 232, 5.2, 49.0, 1.6, [p("piece", 60)], "42 g ragi flour cooked dry, no ghee", "recipe"),
    ("Makki ki Roti", ["makke ki roti", "corn roti"], 255, 5.6, 53.0, 2.8, [p("piece", 65)], "45 g makki atta cooked on tawa, no ghee", "recipe"),
    ("Missi Roti", ["besan roti", "punjabi missi roti"], 268, 11.8, 46.0, 4.2, [p("piece", 55)], "50:50 wheat atta and besan with spices, 2 g oil", "recipe"),
    ("Multigrain Roti", ["7 grain roti", "mixed millet chapati"], 246, 9.8, 47.5, 2.2, [p("piece", 42)], "30 g wheat, jowar, ragi and besan blend, no ghee", "recipe"),
    ("Plain Triangle Paratha", ["sada paratha", "tawa paratha", "parotta home"], 312, 7.8, 48.5, 9.6, [p("piece", 60)], "40 g wheat atta roasted with 5 g oil/ghee", "recipe"),
    ("Aloo Paratha", ["potato stuffed paratha", "alu paratha"], 258, 5.6, 41.5, 7.8, [p("piece", 100), p("large dhaba", 140)], "45 g atta + 45 g spiced potato + 6 g oil/ghee", "recipe"),
    ("Paneer Paratha", ["cottage cheese paratha"], 286, 11.2, 34.5, 11.4, [p("piece", 110)], "45 g atta + 50 g grated paneer + 5 g oil/ghee", "recipe"),
    ("Gobhi Paratha", ["cauliflower paratha", "gobi paratha"], 238, 6.2, 37.0, 7.2, [p("piece", 100)], "45 g atta + 45 g grated gobhi + 5.5 g oil", "recipe"),
    ("Methi Paratha / Thepla", ["thepla", "gujarati methi thepla", "methi paratha"], 285, 7.6, 43.0, 9.2, [p("piece", 45), p("paratha", 70)], "Wheat atta, fresh methi leaves, curd and 4 g oil", "recipe"),
    ("Mooli Paratha", ["radish paratha"], 232, 5.8, 36.5, 7.0, [p("piece", 100)], "45 g atta + grated radish + 5.5 g oil", "recipe"),
    ("Onion Paratha (Pyaz Paratha)", ["pyaaz ka paratha", "kanda paratha"], 254, 6.0, 39.5, 7.8, [p("piece", 95)], "45 g atta + chopped onion + 6 g oil", "recipe"),
    ("Sattu Paratha", ["bihari sattu paratha", "makuni"], 276, 10.4, 42.5, 7.2, [p("piece", 95)], "45 g atta + 30 g spiced sattu + 5 g mustard oil", "recipe"),
    ("Egg Paratha (Anda Paratha)", ["anda paratha", "baida paratha"], 268, 9.8, 32.0, 11.0, [p("piece", 115)], "1 tawa paratha cooked with 1 whole egg and 5 g oil", "recipe"),
    ("Lachha Paratha", ["layered paratha", "kerala parotta", "malabar parotta"], 338, 7.2, 49.0, 12.5, [p("piece", 80)], "Layered flour dough pan-roasted with 9 g fat", "recipe"),
    ("Poori (Whole Wheat, Fried)", ["puri", "atta poori", "luchi"], 356, 7.5, 46.5, 15.6, [p("piece", 30)], "22 g wheat dough deep-fried absorbing 4.5 g oil", "recipe"),
    ("Bhatura", ["bhature", "chole bhature bread"], 342, 7.4, 50.2, 12.4, [p("piece", 80)], "Maida-curd dough deep-fried absorbing 9.5 g oil", "recipe"),
    ("Plain Naan", ["tandoori naan"], 290, 8.7, 54.5, 4.0, [p("piece", 90)], "Leavened maida dough baked in tandoor, no butter", "recipe"),
    ("Butter / Garlic Naan", ["butter naan", "garlic naan"], 326, 8.3, 51.0, 9.8, [p("piece", 100)], "Tandoori naan brushed with 6 g butter and garlic", "recipe"),
    ("Amritsari Kulcha", ["aloo kulcha", "stuffed kulcha"], 284, 7.2, 46.0, 7.8, [p("piece", 110)], "Stuffed potato kulcha baked with 5 g butter", "recipe"),

    # Cooked Rice, Khichdi, Pulao & Biryani (22)
    ("Steamed White Rice (Cooked)", ["ubla chawal", "boiled rice", "plain rice", "bhat", "annam"], 130, 2.7, 28.2, 0.3, RICE_BOWL, "36 g raw white rice boiled in water to 100 g, no oil", "recipe"),
    ("Cooked Brown Rice", ["brown chawal", "red matta rice cooked"], 123, 2.7, 25.6, 1.0, RICE_BOWL, "34 g raw brown rice boiled in water, no oil", "recipe"),
    ("Jeera Rice", ["cumin rice", "zeera chawal"], 158, 2.8, 28.5, 3.6, RICE_BOWL, "Steamed basmati rice tempered with 1 tsp ghee/oil per katori", "recipe"),
    ("Veg Pulao", ["vegetable pulav", "tehri", "masala bhat"], 152, 3.3, 25.8, 4.0, RICE_BOWL, "Basmati rice cooked with mixed vegetables and 1 tsp oil per katori", "recipe"),
    ("Matar Pulao (Peas Pulao)", ["green peas rice"], 154, 3.6, 26.2, 3.8, RICE_BOWL, "Basmati rice cooked with green peas and 1 tsp ghee per katori", "recipe"),
    ("Paneer Pulao", ["paneer tawa pulao"], 178, 6.2, 23.5, 6.6, RICE_BOWL, "Rice tossed with 25 g paneer cubes, veggies and 1 tsp oil per katori", "recipe"),
    ("Soya Chunks Pulao", ["nutrela pulao", "soya tehri", "meal maker rice"], 156, 7.8, 24.0, 3.2, RICE_BOWL, "Rice cooked with hydrated soya chunks and 1 tsp oil per katori", "recipe"),
    ("Moong Dal Khichdi", ["dal khichdi", "kichdi", "pongal"], 128, 4.8, 21.5, 2.6, RICE_BOWL, "50:50 rice and yellow moong dal pressure-cooked with 0.7 tsp ghee per katori", "recipe"),
    ("Masala Vegetable Khichdi", ["mix dal khichdi", "dalia khichdi"], 132, 4.9, 20.8, 3.2, RICE_BOWL, "Rice, moong dal and vegetables with 1 tsp ghee tadka per katori", "recipe"),
    ("Ven Pongal (Ghee Khara Pongal)", ["khara pongal", "venpongal"], 168, 4.6, 23.5, 6.2, RICE_BOWL, "Rice and moong dal tempered with cashew, pepper and ghee", "recipe"),
    ("Bisi Bele Bath", ["bisibelebath", "sambar sadam"], 144, 4.5, 22.8, 3.9, RICE_BOWL, "Rice, toor dal, vegetables, tamarind and spice paste with 1 tsp ghee", "recipe"),
    ("Curd Rice (Thayir Sadam)", ["dahi chawal", "bagala bath", "mosaranna"], 118, 3.4, 19.2, 3.1, RICE_BOWL, "Soft rice mixed with home curd and light mustard tadka", "recipe"),
    ("Lemon Rice (Chitranna)", ["nimbu chawal", "elumichai sadam"], 164, 3.4, 26.8, 4.8, RICE_BOWL, "Cooked rice tempered with peanuts, curry leaves, lemon and 1 tsp oil", "recipe"),
    ("Tamarind Rice (Puliyogare)", ["pulihora", "puliyodharai"], 172, 3.6, 27.5, 5.2, RICE_BOWL, "Rice tossed with tamarind-sesame paste, peanuts and oil", "recipe"),
    ("Tomato Rice", ["tamatar chawal", "thakkali sadam"], 148, 2.9, 25.4, 3.8, RICE_BOWL, "Rice cooked with onion-tomato masala and 1 tsp oil per katori", "recipe"),
    ("Sabudana Khichdi", ["vrat khichdi", "sago khichdi"], 196, 3.8, 33.5, 5.4, [p("katori", 140), p("plate", 200)], "Soaked sabudana, crushed peanuts, potato and 1 tsp oil per katori", "recipe"),
    ("Veg Biryani", ["vegetable dum biryani"], 168, 4.0, 26.5, 5.2, [p("katori", 150), p("plate", 280)], "Layered basmati rice, mixed vegetables, curd and 1.2 tsp oil/ghee per katori", "recipe"),
    ("Egg Biryani (Anda Biryani)", ["muttai biryani"], 176, 6.8, 23.5, 6.0, [p("plate", 280), p("katori", 150)], "Spiced basmati rice with boiled eggs and 1.2 tsp oil per katori", "recipe"),
    ("Chicken Biryani", ["hyderabadi chicken biryani", "murgh biryani"], 188, 10.5, 21.8, 6.5, [p("plate", 300), p("katori", 160)], "Basmati rice layered with marinated chicken (~35% meat by weight)", "recipe"),
    ("Mutton Biryani", ["gosht biryani"], 204, 10.2, 21.5, 8.6, [p("plate", 300), p("katori", 160)], "Basmati rice layered with spiced mutton pieces", "recipe"),
    ("Veg Fried Rice", ["indo chinese fried rice", "schezwan veg rice"], 166, 3.4, 27.2, 4.8, RICE_BOWL, "Wok-tossed rice with chopped veggies and 1 tsp oil per katori", "recipe"),
    ("Chicken / Egg Fried Rice", ["egg fried rice", "chicken schezwan rice"], 182, 8.2, 24.5, 5.6, RICE_BOWL, "Wok-tossed rice with egg/chicken strips and 1 tsp oil per katori", "recipe"),

    # Cooked Dals, Rajma, Chole & Kadhi (22)
    ("Toor Dal Tadka (Home Style)", ["arhar dal", "yellow dal tadka", "varan", "mess dal"], 114, 5.6, 15.2, 3.4, KATORI, "38 g raw toor dal cooked to 150 g katori with 4.5 g (1 tsp) oil tadka", "recipe"),
    ("Plain Boiled Toor Dal (Varan, No Tadka)", ["sadi dal", "plain varan", "diet dal"], 88, 5.6, 15.5, 0.4, KATORI, "38 g raw toor dal boiled with turmeric and salt, no oil", "recipe"),
    ("Dal Fry (Dhaba / Rich Tadka)", ["punjabi dal fry"], 136, 5.8, 15.6, 5.6, KATORI, "Thick toor-chana dal tempered with onion, tomato and 1.5 tsp ghee/oil", "recipe"),
    ("Yellow Moong Dal (Home Style)", ["moong dal tadka", "mugachi dal", "pesara pappu cooked"], 108, 6.2, 14.5, 2.8, KATORI, "38 g yellow moong dal cooked to 150 g katori with 3.5 g oil tadka", "recipe"),
    ("Whole Green Moong Dal Curry", ["sabut moong dal", "green gram curry"], 118, 6.8, 16.0, 3.0, KATORI, "Soaked green moong pressure-cooked with onion-tomato and 1 tsp oil", "recipe"),
    ("Masoor Dal Tadka", ["red lentil dal", "lal masoor cooked"], 112, 6.4, 15.4, 2.8, KATORI, "Red lentils cooked with garlic-cumin 1 tsp oil tadka per katori", "recipe"),
    ("Kali Masoor / Sabut Masoor Dal", ["black masoor dal", "akkha masoor"], 120, 6.8, 16.2, 3.1, KATORI, "Whole brown lentils cooked with onion-tomato and 1 tsp oil", "recipe"),
    ("Chana Dal Tadka", ["bengal gram dal cooked"], 132, 6.2, 17.8, 4.0, KATORI, "Split chana dal pressure-cooked with 1 tsp oil/ghee tadka", "recipe"),
    ("Dal Makhani (Home Style)", ["maa ki dal", "black urad rajma dal"], 158, 6.4, 16.5, 7.4, KATORI, "Whole black urad and rajma simmered with light butter/cream", "recipe"),
    ("Panchmel / Mix Dal", ["panchratna dal", "mixed lentil dal"], 122, 6.4, 16.2, 3.5, KATORI, "Five-lentil Rajasthani dal with 1 tsp ghee tadka per katori", "recipe"),
    ("Palak Dal (Dal Palak)", ["spinach dal", "keerai kootu"], 104, 5.8, 13.8, 2.9, KATORI, "Toor/moong dal cooked with chopped spinach and 1 tsp oil tadka", "recipe"),
    ("Sambar (South Indian)", ["tiffin sambar", "udupi sambar", "vegetable sambar"], 78, 3.4, 11.8, 2.0, KATORI, "Thin toor dal broth with drumstick, gourds, tamarind and 0.5 tsp oil", "recipe"),
    ("Tomato Pepper Rasam", ["rasam", "charu", "saaru"], 34, 1.1, 5.5, 0.9, KATORI, "Thin tamarind-tomato-pepper broth with light mustard tadka", "recipe"),
    ("Gujarati Kadhi", ["meethi kadhi", "dahi kadhi"], 76, 2.8, 9.2, 3.1, KATORI, "Buttermilk and besan simmered with curry leaves and 0.7 tsp ghee", "recipe"),
    ("Punjabi Kadhi Pakora", ["besan kadhi with pakoda"], 134, 4.8, 12.6, 7.2, KATORI, "Sour curd-besan gravy with 2 small besan pakoras per katori", "recipe"),
    ("Rajma Masala (Home Style)", ["rajma curry", "kidney bean curry"], 134, 6.8, 18.5, 3.7, KATORI, "Boiled rajma in onion-tomato masala with 1 tsp oil per katori", "recipe"),
    ("Rajma Chawal (Home Plate)", ["rajma chawal", "rajma rice"], 132, 4.8, 23.4, 2.0, [p("plate", 300), p("small bowl", 220)], "150 g steamed white rice + 150 g home-style rajma masala", "recipe"),
    ("Dal Chawal (Home Plate)", ["dal chawal", "dal bhat", "varan bhat"], 122, 4.2, 21.7, 1.9, [p("plate", 300), p("small bowl", 220)], "150 g steamed white rice + 150 g home toor dal tadka", "recipe"),
    ("Kadhi Chawal (Home Plate)", ["kadhi chawal", "kadhi rice"], 103, 2.8, 18.7, 1.7, [p("plate", 300), p("small bowl", 220)], "150 g steamed white rice + 150 g home kadhi", "recipe"),
    ("Chole Chawal (Home Plate)", ["chole chawal", "chana chawal"], 139, 4.7, 24.0, 2.6, [p("plate", 300), p("small bowl", 220)], "150 g steamed white rice + 150 g Punjabi chole", "recipe"),
    ("Punjabi Chole / Chana Masala", ["chole", "amritsari chole", "chickpea curry"], 148, 6.6, 19.8, 4.8, KATORI, "Boiled kabuli chana in onion-tomato spice gravy with 1 tsp oil", "recipe"),
    ("Kala Chana Curry / Ghugni", ["black chana sabzi", "kadala curry", "ghugni"], 138, 6.8, 19.2, 3.8, KATORI, "Boiled kala chana in home onion-tomato gravy with 1 tsp oil", "recipe"),
    ("Lobia / Rongia Masala", ["black eyed peas curry", "chawli bhaji"], 128, 6.9, 18.2, 3.1, KATORI, "Boiled lobia in tomato-ginger gravy with 1 tsp oil per katori", "recipe"),
    ("Matki Usal (Sprouted Moth Curry)", ["usal", "matki chi usal"], 124, 6.4, 17.5, 3.2, KATORI, "Sprouted moth beans cooked Maharashtrian style with 1 tsp oil", "recipe"),
    ("Boiled Chickpeas / Chana (Plain)", ["uble chole", "boiled kala chana"], 164, 8.9, 27.4, 2.6, KATORI, "Boiled chickpeas with salt and lemon, no oil", "recipe"),
    ("Boiled Rajma (Plain)", ["uble rajma", "boiled kidney beans"], 127, 8.7, 22.8, 0.5, KATORI, "Boiled red kidney beans, no oil", "recipe"),

    # Paneer, Tofu, Soya & Vegetable Sabzis (40)
    ("Paneer Bhurji", ["scrambled paneer", "paneer bhurjee"], 218, 13.8, 5.6, 15.6, DRY_SABZI, "70 g fresh paneer scrambled with onion, tomato and 3 g oil per 100 g", "recipe"),
    ("Low-Fat Paneer Bhurji", ["diet paneer bhurji"], 156, 16.5, 5.8, 7.4, DRY_SABZI, "Low-fat toned paneer scrambled with onion, tomato and 2 g oil", "recipe"),
    ("Palak Paneer", ["saag paneer", "spinach cottage cheese"], 168, 9.6, 6.8, 11.6, GRAVY, "Paneer cubes in blanched spinach puree with 1 tsp oil per katori", "recipe"),
    ("Matar Paneer", ["peas paneer curry", "mutter paneer"], 164, 8.8, 9.8, 10.2, GRAVY, "Paneer and green peas in home onion-tomato gravy", "recipe"),
    ("Kadai Paneer", ["capsicum paneer sabzi"], 188, 10.2, 7.6, 13.0, GRAVY, "Paneer, bell peppers and onion tossed in kadai masala", "recipe"),
    ("Paneer Butter Masala / Shahi Paneer", ["paneer makhani"], 224, 9.2, 9.5, 16.8, GRAVY, "Paneer in rich tomato-cashew-butter gravy", "recipe"),
    ("Paneer Tikka (Grilled / Tandoori)", ["tandoori paneer tikka", "achari paneer tikka"], 212, 14.6, 5.4, 14.8, [p("piece", 30), p("plate", 180)], "Paneer cubes marinated in hung curd and spices, grilled", "recipe"),
    ("Chilli Paneer (Dry / Semi-Gravy)", ["paneer chilly"], 208, 11.0, 12.5, 12.8, [p("katori", 140), p("plate", 200)], "Pan-seared paneer tossed with capsicum, onion and soy-chilli sauce", "recipe"),
    ("Tofu Bhurji / Stir-Fry", ["scrambled soya paneer"], 136, 11.8, 5.2, 7.6, DRY_SABZI, "Firm tofu crumbled with onion, tomato, turmeric and 1 tsp oil", "recipe"),
    ("Soya Chunks Sabzi / Curry", ["nutrela sabzi", "meal maker curry", "soya wadi"], 128, 13.5, 10.2, 3.6, KATORI, "30 g dry soya chunks boiled and cooked in onion-tomato masala + 1 tsp oil", "recipe"),
    ("Soya Keema Matar", ["veg keema", "soya granules sabzi"], 134, 14.2, 11.0, 3.8, DRY_SABZI, "Hydrated soya granules cooked with green peas and 1 tsp oil", "recipe"),
    ("Dry Soya Chunks Stir-Fry", ["high protein soya roast", "chilli soya"], 146, 16.8, 10.8, 4.0, DRY_SABZI, "Boiled squeezed soya chunks pan-tossed with spices, capsicum and 1 tsp oil", "recipe"),
    ("Aloo Gobhi (Dry)", ["potato cauliflower sabzi", "alu gobi"], 108, 2.4, 13.5, 5.0, DRY_SABZI, "Potato and cauliflower cooked dry with 1 tsp oil per katori", "recipe"),
    ("Aloo Matar (Gravy)", ["potato peas curry"], 104, 2.9, 13.8, 4.1, GRAVY, "Potato and green peas in light tomato gravy with 1 tsp oil", "recipe"),
    ("Jeera Aloo", ["cumin potatoes", "sukhe aloo"], 132, 2.2, 18.5, 5.6, DRY_SABZI, "Boiled diced potatoes tempered with cumin and 1 tsp oil per katori", "recipe"),
    ("Aloo Methi", ["potato fenugreek sabzi"], 118, 2.9, 15.2, 5.1, DRY_SABZI, "Potatoes sauteed with fresh methi leaves and 1 tsp oil", "recipe"),
    ("Aloo Palak", ["potato spinach sabzi"], 98, 2.8, 12.0, 4.4, DRY_SABZI, "Potatoes cooked with chopped spinach and 1 tsp oil", "recipe"),
    ("Aloo Shimla Mirch", ["potato capsicum sabzi"], 106, 2.0, 13.6, 4.8, DRY_SABZI, "Potatoes and bell peppers sauteed with 1 tsp oil", "recipe"),
    ("Dum Aloo", ["kashmiri dum aloo"], 154, 2.6, 17.8, 8.2, GRAVY, "Baby potatoes simmered in spiced curd-tomato gravy", "recipe"),
    ("Bhindi Masala / Bhindi Fry (Home)", ["ladyfinger sabzi", "vendakkai poriyal", "bhendi bhaji"], 104, 2.4, 9.8, 6.2, DRY_SABZI, "Cut bhindi sauteed with onion and 1.2 tsp oil per katori to stop stickiness", "recipe"),
    ("Baingan Bharta", ["roasted brinjal mash", "vangyache bharit"], 92, 1.8, 8.8, 5.6, DRY_SABZI, "Fire-roasted mashed baingan cooked with onion, tomato and 1 tsp oil", "recipe"),
    ("Aloo Baingan", ["potato brinjal sabzi"], 98, 1.9, 12.4, 4.6, DRY_SABZI, "Eggplant and potato cooked home style with 1 tsp oil", "recipe"),
    ("Lauki ki Sabzi (Bottle Gourd)", ["ghiya sabzi", "dudhi bhaji"], 64, 1.2, 5.8, 4.0, KATORI, "Steamed bottle gourd with light 1 tsp oil cumin tadka per katori", "recipe"),
    ("Lauki Chana Dal", ["ghiya chana dal", "dudhi chana"], 98, 4.2, 12.6, 3.6, KATORI, "Bottle gourd pressure-cooked with chana dal and 1 tsp oil", "recipe"),
    ("Tori / Turai ki Sabzi", ["ridge gourd sabzi", "dodka bhaji"], 68, 1.5, 6.4, 4.1, KATORI, "Ridge gourd cooked in its own moisture with 1 tsp oil per katori", "recipe"),
    ("Tinda / Parwal ki Sabzi", ["parwal aloo", "apple gourd sabzi", "kundru sabzi"], 78, 1.6, 8.2, 4.4, DRY_SABZI, "Gourd vegetable sauteed home style with 1 tsp oil", "recipe"),
    ("Karela Pyaz (Bitter Gourd Stir-Fry)", ["karela sabzi", "pavakkai fry"], 114, 2.1, 10.2, 7.2, DRY_SABZI, "Sliced bitter gourd and onions slow-cooked with 1.5 tsp oil", "recipe"),
    ("Patta Gobhi Matar (Cabbage Peas)", ["band gobhi sabzi", "cabbage thoran", "kobi chi bhaji"], 82, 2.4, 8.6, 4.2, DRY_SABZI, "Shredded cabbage and peas stir-fried with mustard and 1 tsp oil", "recipe"),
    ("Mix Veg Sabzi (Home Style)", ["mixed vegetable dry", "subz miloni"], 106, 2.8, 11.4, 5.4, DRY_SABZI, "Carrot, beans, peas, gobhi and potato cooked with 1 tsp oil per katori", "recipe"),
    ("Farasbi / Beans Poriyal", ["french beans sabzi", "beans thoran", "gawar phali"], 84, 2.5, 8.8, 4.4, DRY_SABZI, "Chopped green beans cooked with grated coconut and 1 tsp oil", "recipe"),
    ("Mushroom Masala / Matar Mushroom", ["khumb matar", "mushroom do pyaza"], 108, 4.2, 8.4, 6.4, GRAVY, "Button mushrooms and peas in onion-tomato masala with 1 tsp oil", "recipe"),
    ("Palak Corn (Spinach Corn)", ["methi corn", "corn palak"], 116, 4.2, 13.0, 5.2, GRAVY, "Sweet corn kernels simmered in spinach puree with 1 tsp oil/butter", "recipe"),
    ("Besan Gatte ki Sabzi", ["rajasthani gatta curry"], 156, 6.8, 16.5, 7.0, GRAVY, "Steamed besan dumplings in spiced curd gravy", "recipe"),
    ("Pithla / Zunka", ["besan pithla", "jhunka"], 124, 6.2, 14.2, 4.8, KATORI, "Gram flour cooked with onion, chillies and 1 tsp oil", "recipe"),
    (" Bharwa Baingan / Mirchi ka Salan", ["gutti vankaya", "stuffed brinjal"], 142, 3.2, 10.5, 9.8, GRAVY, "Baby brinjals in peanut-sesame-coconut masala", "recipe"),
    ("Avial (Kerala Mixed Veg)", ["aviyal"], 118, 2.4, 11.2, 7.2, KATORI, "Mixed gourds and tubers cooked with coconut-curd paste and coconut oil", "recipe"),
    ("Sarson ka Saag", ["mustard greens saag"], 112, 3.8, 8.6, 7.0, KATORI, "Mustard and spinach greens slow-cooked with makki atta and 1 tsp ghee", "recipe"),
    ("Chana Batata / Sukha Kala Chana", ["ashtami kala chana", "sukhe chane"], 154, 7.8, 21.5, 4.2, DRY_SABZI, "Boiled kala chana tossed dry with spices and 1 tsp oil", "recipe"),
    ("Raw Banana / Vazhakkai Stir-Fry", ["kache kele ki sabzi", "vazhakkai podimas"], 138, 1.8, 22.5, 4.6, DRY_SABZI, "Steamed raw plantain cubes tossed with spices and 1 tsp oil", "recipe"),
    ("Bharta / Chokha (Aloo Chokha)", ["aloo bharta", "bihari chokha"], 102, 2.0, 16.8, 3.0, DRY_SABZI, "Boiled mashed potato with onion, green chilli and 0.5 tsp mustard oil", "recipe"),

    # Egg, Chicken, Fish & Mutton Dishes (22)
    ("Boiled Whole Egg", ["ubla anda", "hard boiled egg", "siddha dim"], 155, 12.6, 1.1, 10.6, [p("egg", 50)], "Hard-boiled whole chicken egg, peeled, no oil", "recipe"),
    ("Boiled Egg White", ["uble ande ki safedi", "boiled egg albumin"], 52, 10.9, 0.7, 0.2, [p("egg white", 33)], "Hard-boiled egg white only, yolk removed, no oil", "recipe"),
    ("Masala Omelette (2 Eggs)", ["anda omelette", "indian masala omelet"], 184, 11.4, 2.8, 14.2, [p("omelette (2 eggs)", 120), p("single-egg omelette", 60)], "2 whole eggs whisked with onion, chilli, tomato and 4.5 g (1 tsp) oil", "recipe"),
    ("Egg White Omelette (3 Whites)", ["diet white omelette"], 92, 9.8, 2.4, 4.6, [p("omelette (3 whites)", 120)], "3 egg whites with veggies cooked in 4.5 g (1 tsp) oil", "recipe"),
    ("Egg Bhurji (Anda Bhurji)", ["scrambled indian eggs", "akuri"], 178, 10.8, 4.2, 13.2, [p("katori", 140), p("plate", 200)], "2 eggs scrambled with onion, tomato and 5 g oil", "recipe"),
    ("Half Fry / Sunny Side Up Egg", ["fried egg", "bullseye egg"], 196, 12.2, 0.8, 15.8, [p("egg", 56)], "1 egg fried on tawa with 3 g oil", "recipe"),
    ("Egg Curry (AndaTari)", ["muttai kulambu", "dimer dalna", "egg masala"], 146, 8.2, 6.4, 9.8, [p("katori", 150), p("bowl", 220)], "Boiled eggs in home onion-tomato masala gravy", "recipe"),
    ("Boiled / Poached Chicken Breast", ["ubla chicken", "steamed gym chicken"], 165, 31.0, 0.0, 3.6, [p("breast", 150), p("katori cubes", 120)], "Skinless chicken breast boiled/poached, cooked weight, no oil", "recipe"),
    ("Grilled / Tandoori Chicken Breast", ["chicken tikka breast", "airfryer chicken"], 178, 29.5, 2.2, 5.4, [p("breast", 150), p("katori cubes", 120)], "Skinless chicken breast marinated in curd-spices with 2 g oil", "recipe"),
    ("Tandoori Chicken (Bone-in Weight, Edible)", ["roasted murgh tandoori"], 195, 25.8, 2.5, 9.0, [p("quarter", 150), p("half bird", 300)], "Edible roasted tandoori chicken meat marinated in curd and spices", "recipe"),
    ("Chicken Tikka (Boneless)", ["murgh tikka", "hariyali chicken tikka"], 186, 26.5, 3.0, 7.4, [p("piece", 30), p("plate", 180)], "Boneless chicken chunks marinated in hung curd, skewered and roasted", "recipe"),
    ("Home-Style Chicken Curry", ["tari wala chicken", "kozhi kulambu", "murgir jhol"], 162, 17.5, 5.2, 7.8, [p("katori", 150), p("bowl", 200)], "Skinless chicken cooked in onion-tomato-ginger gravy with 1 tsp oil/katori", "recipe"),
    ("Kadai / Bhuna Chicken", ["chicken sukha", "pepper chicken dry"], 188, 19.8, 5.8, 9.4, [p("katori", 150), p("bowl", 200)], "Semi-dry chicken tossed with capsicum, onion and roasted spices", "recipe"),
    ("Butter Chicken (Murgh Makhani)", ["chicken makhani"], 228, 15.8, 7.5, 15.0, [p("katori", 150), p("bowl", 200)], "Tandoori chicken in tomato-cashew-butter-cream gravy", "recipe"),
    ("Palak Chicken (Saagwala)", ["spinach chicken"], 158, 18.2, 4.8, 7.2, [p("katori", 150), p("bowl", 200)], "Boneless chicken cooked in spinach puree with 1 tsp oil", "recipe"),
    ("Chicken Keema Matar", ["minced chicken curry"], 176, 19.2, 5.6, 8.4, [p("katori", 150), p("bowl", 220)], "Lean minced chicken cooked with green peas and spices", "recipe"),
    ("Chicken Clear Soup", ["murgh shorba", "chicken broth"], 48, 6.5, 2.2, 1.4, [p("bowl", 220), p("cup", 150)], "Shredded chicken breast in clear ginger-garlic stock, no cream", "recipe"),
    ("Home Fish Curry (Rohu / Surmai)", ["macher jhol", "meen kulambu", "fish curry"], 138, 14.8, 4.2, 6.8, [p("katori", 150), p("bowl", 200)], "Fresh fish simmered in mustard/tamarind-tomato gravy with 1 tsp oil", "recipe"),
    ("Tawa Fish Fry", ["seer fish tawa fry", "paplet fry", "meen varuval"], 198, 21.5, 4.5, 10.4, [p("piece", 80), p("fillet", 110)], "Spice-marinated fish shallow-seared on tawa with 1 tsp oil", "recipe"),
    ("Prawn Masala / Sukka", ["jhinga masala", "chemmeen roast"], 144, 17.6, 5.4, 5.6, [p("katori", 150)], "Prawns cooked with onion, tomato, kokum/tamarind and 1 tsp oil", "recipe"),
    ("Mutton Curry / Rogan Josh", ["gosht ka salan", "kosha mangsho"], 196, 17.8, 4.8, 11.6, [p("katori", 150), p("bowl", 200)], "Bone-out mutton slow-cooked in spiced onion-curd gravy", "recipe"),
    ("Seekh Kebab (Chicken)", ["murgh seekh kabab"], 182, 23.5, 3.8, 8.0, [p("piece", 50), p("plate", 200)], "Minced chicken kebab grilled on skewer", "recipe"),

    # Breakfasts, Tiffins, Snacks, Salads & Drinks (70)
    ("Kanda / Batata Poha", ["poha cooked", "indori poha", "aval upma"], 142, 3.2, 24.5, 3.6, [p("katori", 130), p("plate", 200)], "Flattened rice cooked with onion, peanuts and 1 tsp oil per plate", "recipe"),
    ("Rava Upma", ["suji upma", "uppittu", "khara bath"], 148, 3.8, 22.8, 4.6, [p("katori", 150), p("plate", 200)], "Roasted suji cooked with veggies, mustard and 1 tsp oil/ghee per katori", "recipe"),
    ("Semiya / Vermicelli Upma", ["namkeen seviyan", "semiya pulao"], 152, 4.4, 24.8, 4.0, [p("katori", 150), p("plate", 200)], "Wheat vermicelli cooked with vegetables and 1 tsp oil", "recipe"),
    ("Cooked Porridge Oats (with Milk)", ["milk oatmeal", "doodh wale oats"], 98, 4.4, 14.8, 2.4, [p("bowl", 250), p("katori", 150)], "40 g rolled oats cooked in 150 ml toned milk + water, no sugar", "recipe"),
    ("Masala Vegetable Oats (Cooked)", ["savoury oats", "namkeen oats"], 76, 2.8, 11.8, 2.0, [p("bowl", 250), p("katori", 150)], "40 g oats cooked in water with vegetables and 0.5 tsp oil", "recipe"),
    ("Namkeen Vegetable Daliya", ["broken wheat upma", "lapsi khichdi"], 114, 3.8, 18.8, 2.6, [p("bowl", 220), p("katori", 150)], "Cracked wheat pressure-cooked with veggies and 0.7 tsp ghee", "recipe"),
    ("Meetha Daliya (Milk Broken Wheat)", ["sweet dalia porridge"], 118, 4.2, 19.5, 2.6, [p("bowl", 220), p("katori", 150)], "Broken wheat cooked in toned milk with 1 tsp jaggery", "recipe"),
    ("Steamed Rice Idli", ["idli", "idly"], 146, 4.4, 30.2, 0.6, [p("idli", 45), p("plate", 135)], "Fermented rice-urad batter steamed in moulds, no oil", "recipe"),
    ("Rava Idli", ["semolina idli", "mtr rava idli"], 178, 4.8, 28.5, 5.0, [p("idli", 55)], "Suji-curd batter tempered with mustard, cashew and ghee, steamed", "recipe"),
    ("Ragi Idli", ["finger millet idli"], 142, 4.6, 28.8, 0.8, [p("idli", 45)], "Fermented ragi-urad batter steamed, no oil", "recipe"),
    ("Plain Roast Dosa", ["sada dosa", "dosai"], 198, 4.8, 34.5, 4.6, [p("dosa", 80)], "Fermented rice-urad crepe cooked on tawa with 3.5 g (0.8 tsp) oil", "recipe"),
    ("Masala Dosa", ["potato dosa", "mysore masala dosa"], 214, 4.6, 33.8, 6.8, [p("dosa", 150)], "Crisp dosa filled with 65 g potato bhaji, cooked with 1.5 tsp oil", "recipe"),
    ("Rava Dosa", ["crispy suji dosa"], 226, 4.5, 34.0, 8.0, [p("dosa", 100)], "Lacy suji-rice crepe cooked with 1.5 tsp oil", "recipe"),
    ("Ragi Dosa", ["nachni dosa", "finger millet crepe"], 182, 4.8, 32.0, 3.8, [p("dosa", 80)], "Ragi flour crepe cooked on tawa with 3 g oil", "recipe"),
    ("Pesarattu (Green Moong Dosa)", ["moong dal dosa", "pesarattu"], 188, 9.2, 27.5, 4.6, [p("dosa", 90)], "Ground whole green moong crepe cooked with 4 g oil", "recipe"),
    ("Adai (Mixed Lentil Dosa)", ["paruppu adai"], 204, 8.8, 30.2, 5.2, [p("dosa", 95)], "Rice and four-lentil protein crepe cooked with 1 tsp oil", "recipe"),
    ("Onion Tomato Uttapam", ["uthappam", "ooththappam"], 176, 4.6, 30.0, 4.2, [p("piece", 110)], "Thick dosa batter topped with onion, tomato and 4 g oil", "recipe"),
    ("Appam / Paniyaram", ["palappam", "kuzhi paniyaram", "paddu", "appe"], 172, 4.2, 31.0, 3.6, [p("piece", 35), p("plate", 140)], "Fermented rice batter cooked with minimal oil", "recipe"),
    ("Medu Vada", ["ulundu vadai", "urad dal vada"], 288, 9.8, 31.5, 13.6, [p("vada", 50)], "Ground urad batter deep-fried", "recipe"),
    ("Besan Chilla", ["besan cheela", "gram flour pancake", "pudla"], 196, 10.2, 24.5, 6.4, [p("chilla", 75)], "38 g besan + onion/tomato cooked on tawa with 3.5 g oil", "recipe"),
    ("Moong Dal Chilla", ["moonglet", "yellow moong pancake"], 184, 10.6, 24.2, 5.0, [p("chilla", 80)], "Ground soaked moong dal batter cooked with 3.5 g oil", "recipe"),
    ("Paneer Stuffed Moong Chilla", ["high protein chilla"], 204, 12.8, 19.5, 8.2, [p("chilla", 120)], "Moong dal chilla stuffed with 35 g grated paneer", "recipe"),
    ("Oats Besan Chilla", ["oats cheela"], 188, 8.6, 25.8, 5.6, [p("chilla", 80)], "Ground oats and besan pancake cooked with 3.5 g oil", "recipe"),
    ("Coconut Chutney", ["nariyal chutney", "thengai chutney"], 218, 2.8, 8.5, 19.4, [p("tbsp", 20), p("small katori", 50)], "Fresh coconut ground with roasted chana and mustard tadka", "recipe"),
    ("Green Mint Coriander Chutney", ["hari chutney", "pudina dhaniya chutney"], 42, 2.2, 6.8, 0.6, [p("tbsp", 15), p("small katori", 40)], "Fresh coriander, mint, green chilli and lemon, no oil", "recipe"),
    ("Peanut Chutney", ["groundnut chutney", "palli chutney"], 248, 9.8, 10.4, 18.8, [p("tbsp", 20), p("small katori", 50)], "Roasted peanuts ground with garlic, tamarind and light tadka", "recipe"),
    ("Tomato Onion Kara Chutney", ["red dosa chutney"], 96, 1.8, 10.6, 5.2, [p("tbsp", 20), p("small katori", 50)], "Sauteed onion, tomato and red chillies ground with 0.5 tsp oil", "recipe"),
    ("Khaman Dhokla", ["besan dhokla", "steamed khaman"], 162, 6.8, 24.8, 4.0, [p("piece", 35), p("plate", 140)], "Steamed fermented besan sponge with light mustard-sesame tadka", "recipe"),
    ("Khandvi", ["patuli", "gujarati khandvi"], 144, 6.2, 16.8, 5.8, [p("plate", 120)], "Rolled besan-buttermilk sheets tempered with sesame and coconut", "recipe"),
    ("Sprouts Chaat / Bhel", ["moong sprouts salad", "ankurit chaat"], 74, 5.2, 12.2, 0.6, [p("bowl", 150), p("katori", 100)], "Steamed moong sprouts tossed with onion, tomato, cucumber and lemon, no oil", "recipe"),
    ("Kala Chana Chaat", ["boiled chana salad", "protein chana chaat"], 136, 7.2, 22.4, 2.0, [p("bowl", 160), p("katori", 110)], "Boiled kala chana with chopped onion, tomato, cucumber and lemon, no oil", "recipe"),
    ("Peanut Masala / Boiled Peanut Chaat", ["singdana chaat", "masala kadalai"], 234, 10.8, 14.5, 14.8, [p("katori", 100)], "Boiled peanuts tossed with onion, tomato, coriander and lemon", "recipe"),
    ("Paneer Salad Bowl", ["grilled paneer salad"], 138, 9.4, 6.2, 8.4, [p("bowl", 200)], "80 g paneer cubes tossed with 120 g cucumber, tomato, bell pepper and lemon", "recipe"),
    ("Chicken Salad Bowl", ["boiled chicken salad", "gym chicken bowl"], 108, 15.8, 4.6, 2.8, [p("bowl", 220)], "110 g boiled/grilled chicken breast with 110 g fresh salad veggies", "recipe"),
    ("Kachumber / Green Salad", ["kheera tamatar pyaz salad", "indian green salad"], 24, 0.9, 5.0, 0.2, [p("plate", 150), p("katori", 100)], "Sliced cucumber, tomato, onion, carrot and lemon, no dressing", "recipe"),
    ("Cucumber Tomato Raita", ["veg raita", "curd pachadi", "koshimbir"], 58, 3.1, 5.2, 2.7, [p("katori", 150), p("small katori", 100)], "Home curd whisked with grated cucumber, tomato and roasted jeera, no oil", "recipe"),
    ("Boondi Raita", ["bundi raita"], 98, 3.6, 9.4, 5.2, [p("katori", 150), p("small katori", 100)], "Curd mixed with soaked besan boondi and roasted cumin", "recipe"),
    ("Roasted Makhana (Light Ghee)", ["ghee roasted foxnuts"], 396, 8.8, 69.5, 9.5, [p("katori", 25), p("bowl", 40)], "Popped makhana roasted in 0.5 tsp ghee per katori", "recipe"),
    ("Bhel Puri", ["sukha bhel", "jhalmuri"], 218, 5.4, 36.8, 5.6, [p("plate", 120), p("katori", 70)], "Puffed rice, sev, onion, potato, tomato and chutneys", "recipe"),
    ("Pani Puri / Golgappa", ["puchka", "gol gappe", "pakodi"], 186, 4.2, 31.5, 4.8, [p("piece", 20), p("plate", 120)], "Crisp puris filled with potato-chana mash and spiced water", "recipe"),
    ("Samosa (Aloo)", ["punjabi samosa", "singara"], 298, 5.2, 35.8, 14.8, [p("piece", 80), p("small", 50)], "Deep-fried maida pastry stuffed with spiced potato and peas", "recipe"),
    ("Onion / Palak Pakora (Bhajiya)", ["kanda bhaji", "pyaz pakoda", "bajji"], 312, 7.6, 33.5, 16.4, [p("piece", 20), p("plate", 100)], "Onion/spinach coated in besan batter and deep-fried", "recipe"),
    ("Bread Pakora", ["stuffed bread pakoda"], 286, 6.8, 34.2, 13.6, [p("piece", 95)], "Bread triangle dipped in besan batter and deep-fried", "recipe"),
    ("Sabudana Vada", ["sago vada"], 292, 4.4, 39.5, 13.0, [p("vada", 55)], "Sabudana, potato and peanut patty fried crisp", "recipe"),
    ("Vada Pav", ["mumbai wada pav"], 264, 6.2, 38.5, 9.4, [p("piece", 115)], "1 ladi pav + 1 batata vada + dry garlic chutney", "recipe"),
    ("Pav Bhaji", ["butter pav bhaji"], 194, 5.2, 27.6, 7.0, [p("plate", 280), p("katori", 150)], "Mashed vegetable bhaji with 2 buttered ladi pavs", "recipe"),
    ("Misal Pav", ["puneri misal", "kolhapuri misal"], 188, 6.4, 26.8, 6.2, [p("plate", 300)], "Sprouted matki usal with farsan and 2 ladi pavs", "recipe"),
    ("Aloo Tikki", ["potato cutlet", "ragda pattice patty"], 234, 4.0, 32.8, 9.6, [p("piece", 60)], "Shallow-fried spiced mashed potato patty", "recipe"),
    ("Veg Grilled Sandwich", ["cucumber tomato sandwich", "bombay sandwich"], 212, 6.4, 32.5, 6.2, [p("sandwich", 150)], "2 whole wheat bread slices, veggies, green chutney and 4 g butter", "recipe"),
    ("Paneer Tikka / Bhurji Sandwich", ["high protein veg sandwich"], 244, 11.4, 28.0, 9.6, [p("sandwich", 160)], "2 brown bread slices stuffed with 60 g spiced paneer", "recipe"),
    ("Boiled Egg / Omelette Bread Toast", ["bread omelette", "anda bread"], 232, 11.2, 24.5, 9.8, [p("serving", 170)], "2 bread slices toasted with 2-egg omelette and 1 tsp oil", "recipe"),
    ("Peanut Butter Banana Toast", ["pb toast"], 268, 8.6, 36.4, 10.2, [p("slice", 95)], "Whole wheat toast + 1 tbsp peanut butter + half sliced banana", "recipe"),
    ("Cooked Masala Maggi (with Veggies)", ["prepared maggi", "hostel maggi"], 148, 3.6, 21.8, 5.2, [p("bowl", 250)], "1 pack (70 g) instant noodles boiled in water with onion, peas and tastemaker", "recipe"),
    ("Egg Maggi (Cooked)", ["anda maggi"], 158, 6.4, 18.2, 6.6, [p("bowl", 300)], "1 pack Maggi cooked with 1 whole egg", "recipe"),
    ("Masala Chai (Home Milk Tea, 1 tsp Sugar)", ["adrak chai", "elaichi chai", "indian tea"], 54, 1.8, 7.2, 2.0, [p("cup", 150), p("cutting glass", 100), p("mug", 220)], "75 ml toned milk + 75 ml water + tea leaves + 1 tsp (4 g) sugar per 150 ml cup", "recipe"),
    ("Masala Chai (Unsweetened / No Sugar)", ["pheeki chai", "sugarfree chai"], 34, 1.8, 2.6, 1.9, [p("cup", 150), p("mug", 220)], "50:50 toned milk and water brewed with ginger/cardamom, no sugar", "recipe"),
    ("South Indian Filter Coffee (with Sugar)", ["kaapi", "milk coffee"], 62, 2.1, 8.0, 2.4, [p("cup", 150), p("tumbler", 120)], "100 ml toned milk + decoction + 1 tsp sugar", "recipe"),
    ("Black Coffee / Green Tea (Unsweetened)", ["americano", "kali coffee", "green tea"], 2, 0.2, 0.3, 0.0, [p("cup", 150), p("mug", 240)], "Brewed coffee or green tea in water, no milk or sugar", "recipe"),
    ("Cold Coffee (Home Blended)", ["iced milk coffee"], 78, 2.8, 11.4, 2.4, [p("glass", 250)], "Toned milk blended with coffee and 1.5 tsp sugar, no ice cream", "recipe"),
    ("Nimbu Pani (Salted / No Sugar)", ["shikanji namkeen", "fresh lime water"], 8, 0.2, 2.0, 0.0, [p("glass", 250)], "1 lemon squeezed in water with black salt and roasted jeera, no sugar", "recipe"),
    ("Sweet Nimbu Pani (1.5 tsp Sugar)", ["meethi shikanji", "lemonade"], 34, 0.2, 8.6, 0.0, [p("glass", 250)], "Fresh lemon water with 6 g sugar", "recipe"),
    ("Sweet Lassi", ["punjabi lassi"], 92, 3.2, 13.8, 2.7, [p("glass", 250)], "Home curd blended with water and 2 tsp sugar", "recipe"),
    ("Sattu Drink (Namkeen Sattu Sharbat)", ["bihari sattu cooler", "protein sattu drink"], 68, 3.8, 11.2, 0.9, [p("glass", 250)], "30 g roasted chana sattu mixed in water with lemon, jeera and salt", "recipe"),
    ("Banana Milkshake (No Added Sugar)", ["kela shake"], 82, 3.0, 14.2, 1.6, [p("glass", 250)], "1 medium banana blended with 150 ml toned milk, no sugar", "recipe"),
    ("Whey Banana Oats Smoothie", ["gym bulking shake", "post workout smoothie"], 124, 9.8, 15.6, 2.4, [p("shaker", 350)], "1 scoop whey + 1 banana + 30 g oats + 200 ml toned milk", "recipe"),
    ("Rice Kheer / Payasam", ["chawal ki kheer", "pal payasam"], 142, 4.0, 21.8, 4.4, [p("katori", 150), p("small katori", 100)], "Milk simmered with rice, cardamom, nuts and sugar", "recipe"),
    ("Suji ka Halwa", ["sheera", "rava kesari"], 268, 4.2, 38.5, 10.8, [p("small katori", 80), p("katori", 130)], "Roasted suji cooked with water/milk, sugar and ghee", "recipe"),
    ("Gajar ka Halwa", ["carrot halwa"], 216, 4.4, 29.8, 8.8, [p("small katori", 90), p("katori", 140)], "Grated carrots slow-cooked in milk, khoya, sugar and ghee", "recipe"),
    ("Gulab Jamun", ["kala jamun"], 318, 4.8, 52.0, 10.2, [p("piece", 45)], "Khoya dumpling fried and soaked in sugar syrup", "recipe"),
    ("Besan Ladoo", ["besan ke laddu", "boondi ladoo", "motichoor ladoo"], 462, 9.2, 54.0, 23.4, [p("ladoo", 35)], "Roasted besan, ghee and sugar shaped into ladoo", "recipe"),
]


PACKAGED_STAPLES: list[tuple] = [
    # Dairy & High-Protein Packaged (24)
    ("Amul Taaza Toned Milk", ["amul toned doodh", "tetrapak milk"], 58, 3.0, 4.7, 3.0, LIQUID, "Amul Taaza nutrition label per 100 ml", "label"),
    ("Amul Gold Full Cream Milk", ["amul gold doodh"], 87, 3.1, 4.7, 6.0, LIQUID, "Amul Gold nutrition label per 100 ml", "label"),
    ("Amul Slim 'n' Trim Skimmed Milk", ["amul slim milk", "zero fat milk"], 35, 3.5, 5.0, 0.1, LIQUID, "Amul Slim n Trim nutrition label per 100 ml", "label"),
    ("Amul Cow Milk", ["amul gai doodh"], 63, 3.2, 4.7, 3.5, LIQUID, "Amul Cow Milk nutrition label per 100 ml", "label"),
    ("Amul Masti Dahi (Cup / Pouch)", ["amul curd", "packaged dahi"], 63, 3.7, 4.4, 3.1, [p("katori", 150), p("cup", 200), p("small cup", 85)], "Amul Masti Dahi nutrition label per 100 g", "label"),
    ("Amul Fresh Malai Paneer", ["amul paneer cube"], 296, 20.0, 4.5, 22.0, [p("katori cubes", 100), p("pack", 200), p("slice", 50), p("cube", 15)], "Amul Malai Paneer nutrition label per 100 g", "label"),
    ("Amul High Protein Paneer", ["amul protein paneer"], 185, 25.0, 4.5, 7.5, [p("katori cubes", 100), p("pack", 200), p("slice", 50)], "Amul High Protein Paneer nutrition label per 100 g", "label"),
    ("Amul High Protein Buttermilk", ["amul protein chaas", "15g protein buttermilk"], 54, 7.5, 3.8, 0.9, [p("tetrapak", 200)], "Amul High Protein Buttermilk label (15 g protein per 200 ml pack)", "label"),
    ("Amul High Protein Rose Lassi", ["amul protein lassi", "15g protein lassi"], 74, 7.5, 9.2, 0.8, [p("tetrapak", 200)], "Amul High Protein Lassi label (15 g protein per 200 ml pack)", "label"),
    ("Amul High Protein Milkshake / Blueberry Shake", ["amul 20g protein shake"], 82, 10.0, 8.5, 0.9, [p("pack", 200)], "Amul High Protein Shake label per 100 ml", "label"),
    ("Amul Cheese Slice", ["processed cheese slice"], 312, 20.0, 1.5, 25.0, [p("slice", 20)], "Amul Cheese Slice nutrition label per 100 g", "label"),
    ("Amul Cheese Cube", ["cheese chota cube"], 316, 20.0, 1.5, 25.5, [p("cube", 25)], "Amul Processed Cheese Cube label per 100 g", "label"),
    ("Amul Salted Butter", ["makhan", "table butter"], 722, 0.6, 0.0, 80.0, [p("chiplet", 10), p("tsp", 5), p("tbsp", 14)], "Amul Pasteurised Butter nutrition label per 100 g", "label"),
    ("Mother Dairy Toned Milk", ["mother dairy doodh"], 58, 3.0, 4.7, 3.0, LIQUID, "Mother Dairy Toned Milk nutrition label per 100 ml", "label"),
    ("Mother Dairy Classic Dahi", ["mother dairy curd"], 62, 3.6, 4.6, 3.1, [p("katori", 150), p("cup", 200)], "Mother Dairy Classic Curd nutrition label per 100 g", "label"),
    ("Epigamia Natural Greek Yogurt", ["epigamia greek curd", "unsweetened greek yogurt"], 78, 8.3, 4.8, 2.8, [p("cup", 90)], "Epigamia Natural Greek Yogurt nutrition label per 100 g", "label"),
    ("Epigamia Turbo High Protein Yogurt", ["epigamia turbo"], 72, 11.0, 5.0, 0.8, [p("cup", 140)], "Epigamia Turbo Protein Yogurt nutrition label per 100 g", "label"),
    ("Epigamia Everyday Milkshake (25g Protein)", ["epigamia protein shake"], 76, 10.0, 6.8, 1.0, [p("bottle", 250)], "Epigamia Protein Milkshake nutrition label per 100 ml", "label"),
    ("Milky Mist Skyr (High Protein)", ["skyr yogurt", "milky mist protein"], 68, 11.2, 4.5, 0.5, [p("cup", 100), p("tub", 225)], "Milky Mist Skyr nutrition label per 100 g", "label"),
    ("Milky Mist Natural Greek Yogurt", ["milky mist greek curd"], 84, 7.5, 5.2, 3.6, [p("cup", 100)], "Milky Mist Greek Yogurt nutrition label per 100 g", "label"),
    ("Milky Mist Fresh Paneer", ["milky mist malai paneer"], 289, 19.5, 4.0, 21.5, [p("katori cubes", 100), p("pack", 200)], "Milky Mist Paneer nutrition label per 100 g", "label"),
    ("Nestlé a+ Nourish Toned Milk", ["nestle slim milk"], 59, 3.1, 4.8, 3.0, LIQUID, "Nestlé a+ Toned Milk nutrition label per 100 ml", "label"),
    ("Britannia Winkin' Cow Cheese Spread", ["cheese spread"], 248, 12.5, 3.5, 20.0, [p("tbsp", 15), p("tsp", 5)], "Cheese spread nutrition label per 100 g", "label"),
    ("Briyas / Morinaga Firm Soya Tofu", ["packaged soya tofu"], 132, 14.5, 3.2, 6.8, [p("katori cubes", 100), p("pack", 200)], "Packaged soya tofu nutrition label per 100 g", "label"),

    # Whey, Plant Protein & Soya Chunks (12)
    ("Whey Protein Concentrate (80%, Standard)", ["whey scoop", "protein powder", "wpc"], 392, 76.0, 9.5, 5.5, [p("scoop", 33)], "Standard whey concentrate label (~25 g protein per 33 g scoop)", "label"),
    ("Whey Protein Isolate (90%)", ["iso whey", "wpi", "zero carb whey"], 372, 86.0, 2.5, 1.5, [p("scoop", 30)], "Standard whey isolate label (~26 g protein per 30 g scoop)", "label"),
    ("Unflavoured Raw Whey Concentrate", ["raw whey", "asitis whey"], 400, 80.0, 6.5, 6.0, [p("scoop", 30)], "Unflavoured 80% WPC nutrition label per 100 g", "label"),
    ("MuscleBlaze Biozyme Performance Whey", ["mb whey", "muscleblaze scoop"], 386, 69.5, 13.0, 6.2, [p("scoop", 36)], "MuscleBlaze Biozyme Whey label (25 g protein per 36 g scoop)", "label"),
    ("Optimum Nutrition (ON) Gold Standard Whey", ["on whey", "gold standard scoop"], 387, 77.4, 9.7, 4.8, [p("scoop", 31)], "ON Gold Standard 100% Whey label (24 g protein per 31 g scoop)", "label"),
    ("Avvatar Whey Protein", ["avvatar scoop"], 388, 76.5, 9.0, 5.2, [p("scoop", 35)], "Avvatar Whey Protein nutrition label per 100 g", "label"),
    ("Nakpro Perform Whey Concentrate", ["nakpro whey"], 390, 72.7, 11.0, 6.0, [p("scoop", 33)], "Nakpro Perform Whey label (24 g protein per 33 g scoop)", "label"),
    ("Plant Protein Powder (Pea + Brown Rice)", ["vegan protein scoop", "oziva plant protein", "cosmix"], 382, 74.0, 10.5, 4.8, [p("scoop", 34)], "Pea-rice plant protein blend label (~25 g protein per 34 g scoop)", "label"),
    ("Nutrela Soya Chunks (Dry Weight)", ["soya badi dry", "fortune soya chunks", "saffola soya"], 345, 52.0, 33.0, 0.5, [p("katori dry", 50), p("small katori dry", 30)], "Nutrela Soya Chunks label per 100 g dry weight (26 g protein in 50 g)", "label"),
    ("Nutrela Soya Granules / Mini Chunks (Dry)", ["soya keema dry", "mini soya wadi"], 345, 52.0, 33.0, 0.5, [p("katori dry", 50), p("small katori dry", 30)], "Defatted soya granules nutrition label per 100 g dry", "label"),
    ("Creatine Monohydrate", ["creatine scoop"], 0, 0.0, 0.0, 0.0, [p("scoop", 3), p("tsp", 5)], "Pure micronised creatine monohydrate, 0 kcal", "label"),
    ("Skimmed Milk Powder (Everyday / Amul Sagar)", ["milk powder", "dairy whitener"], 358, 35.0, 52.0, 1.0, [p("tbsp", 10)], "Skimmed milk powder nutrition label per 100 g", "label"),

    # Nut Butters, Oats, Muesli, Breads, Bars & Everyday Packaged (44)
    ("Pintola All Natural Unsweetened Peanut Butter", ["natural peanut butter", "unsweetened pb"], 612, 30.0, 18.0, 49.0, [p("tbsp", 16), p("tsp", 5)], "100% roasted peanuts label (9.6 g protein per 32 g serving)", "label"),
    ("Pintola High Protein Peanut Butter (Dark Choc)", ["whey peanut butter", "protein pb"], 568, 37.0, 24.0, 38.0, [p("tbsp", 16), p("tsp", 5)], "Pintola High Protein PB nutrition label per 100 g", "label"),
    ("Classic Sweetened Peanut Butter (Sundrop / MyFitness)", ["creamy peanut butter", "crunchy pb"], 604, 25.0, 22.0, 48.0, [p("tbsp", 16), p("tsp", 5)], "Classic peanut butter nutrition label per 100 g", "label"),
    ("Almond Butter (Unsweetened)", ["badam butter"], 614, 21.0, 19.0, 55.0, [p("tbsp", 16)], "100% roasted almond butter label per 100 g", "label"),
    ("Quaker Oats (Dry)", ["quaker white oats"], 404, 11.8, 68.5, 9.2, [p("katori", 40), p("cup", 80), p("tbsp", 10)], "Quaker Oats India nutrition label per 100 g", "label"),
    ("Saffola Oats (Plain, Dry)", ["saffola plain oats"], 398, 12.2, 69.0, 8.6, [p("katori", 40), p("cup", 80)], "Saffola Plain Oats nutrition label per 100 g", "label"),
    ("Saffola Masala Oats Classic (Dry Mix)", ["masala oats packet"], 378, 10.2, 66.5, 8.0, [p("single pack", 38)], "Saffola Classic Masala Oats dry mix label per 100 g", "label"),
    ("Yoga Bar No Added Sugar Muesli", ["high protein muesli", "yogabar muesli"], 418, 14.5, 62.0, 12.2, [p("bowl serving", 50), p("katori", 40)], "No-added-sugar nuts & seeds muesli label per 100 g", "label"),
    ("Bagrry's Crunchy Muesli", ["fruit and nut muesli"], 412, 9.2, 72.5, 9.5, [p("serving", 40)], "Crunchy muesli nutrition label per 100 g", "label"),
    ("Kellogg's Corn Flakes (Original)", ["makai flakes", "cornflakes"], 376, 7.6, 84.0, 0.8, [p("bowl dry", 30)], "Kellogg's Corn Flakes India label per 100 g", "label"),
    ("Kellogg's Chocos", ["chocos"], 388, 8.5, 79.0, 3.8, [p("bowl dry", 30)], "Kellogg's Chocos nutrition label per 100 g", "label"),
    ("The Whole Truth 20g Protein Bar", ["twt protein bar"], 392, 30.0, 38.0, 14.0, [p("bar", 67)], "20 g protein bar nutrition label (~263 kcal per 67 g bar)", "label"),
    ("Yoga Bar 20g Protein Bar", ["yogabar 20g"], 384, 28.6, 40.0, 13.5, [p("bar", 70)], "Yoga Bar 20 g Protein Bar nutrition label per 100 g", "label"),
    ("Yoga Bar 10g Breakfast Protein Bar", ["yogabar 10g"], 408, 20.0, 48.0, 15.0, [p("bar", 50)], "Yoga Bar 10 g Protein Bar nutrition label per 100 g", "label"),
    ("RiteBite Max Protein Daily 10g Bar", ["max protein bar 10g"], 396, 20.0, 49.0, 13.5, [p("bar", 50)], "Max Protein Daily 10 g Bar label per 100 g", "label"),
    ("RiteBite Max Protein Ultimate 20g Bar", ["max protein 20g"], 388, 28.5, 41.0, 13.0, [p("bar", 70)], "Max Protein 20 g Bar label per 100 g", "label"),
    ("RiteBite Max Protein Chips", ["protein nachos", "protein chips"], 426, 18.0, 56.0, 14.5, [p("pack", 55)], "Max Protein Multigrain Chips label per 100 g", "label"),
    ("Britannia 100% Whole Wheat Bread", ["atta bread", "whole wheat slice"], 252, 8.8, 48.5, 2.4, [p("slice", 28)], "100% whole wheat bread label per 100 g", "label"),
    ("Brown Bread (Britannia / Harvest Gold)", ["brown bread slice"], 258, 8.2, 50.6, 2.2, [p("slice", 28)], "Indian brown bread nutrition label per 100 g", "label"),
    ("Multigrain Bread (English Oven / The Health Factory)", ["seed bread", "high protein bread"], 266, 10.5, 46.0, 4.2, [p("slice", 30)], "Multigrain seeded bread nutrition label per 100 g", "label"),
    ("White Sandwich Bread (Modern / Britannia)", ["maida bread", "white bread slice"], 268, 7.6, 54.0, 2.2, [p("slice", 25)], "White sandwich bread nutrition label per 100 g", "label"),
    ("Ladi Pav / Burger Bun", ["pav bread", "bun"], 276, 8.0, 54.5, 2.8, [p("pav", 38)], "Bakery ladi pav nutrition label per 100 g", "label"),
    ("Dry Roasted Papad (Lijjat Urad Papad)", ["roasted papad", "appalam"], 328, 21.0, 56.0, 1.8, [p("papad", 12)], "Dry flame-roasted urad papad label, no oil", "label"),
    ("Fried Papad", ["tala papad"], 468, 16.5, 44.0, 25.0, [p("papad", 16)], "Deep-fried urad papad", "label"),
    ("Maggi 2-Minute Masala Noodles (Dry Pack)", ["maggi dry cake"], 427, 8.2, 63.5, 15.7, [p("pack", 70)], "Maggi 2-Minute Noodles dry nutrition label per 100 g", "label"),
    ("Sunfeast Yippee Noodles (Dry Pack)", ["yippee noodles"], 442, 8.5, 64.0, 16.8, [p("pack", 65)], "Yippee Noodles dry nutrition label per 100 g", "label"),
    ("Parle-G Glucose Biscuit", ["parle g", "chai biscuit"], 452, 6.7, 78.2, 12.6, [p("biscuit", 5.5), p("small pack", 55)], "Parle-G nutrition label per 100 g", "label"),
    ("Britannia Marie Gold Biscuit", ["marie biscuit", "tea biscuit"], 438, 7.8, 77.5, 10.8, [p("biscuit", 5)], "Britannia Marie Gold nutrition label per 100 g", "label"),
    ("Britannia NutriChoice Digestive Biscuit", ["digestive biscuit", "oats biscuit"], 482, 7.6, 66.0, 20.5, [p("biscuit", 10)], "NutriChoice Digestive nutrition label per 100 g", "label"),
    ("Britannia Good Day Cashew Cookie", ["good day biscuit", "butter cookie"], 502, 6.8, 66.5, 23.0, [p("cookie", 9)], "Good Day Cashew Cookie label per 100 g", "label"),
    ("Monaco / Krackjack Salted Biscuit", ["namkeen biscuit"], 486, 7.5, 67.0, 20.8, [p("biscuit", 4)], "Salted cracker biscuit label per 100 g", "label"),
    ("Rusk / Toast Biscuit (Suji Rusk)", ["chai rusk", "milk rusk"], 428, 9.2, 73.5, 10.8, [p("rusk", 12)], "Bakery suji rusk nutrition label per 100 g", "label"),
    ("Haldiram's Aloo Bhujia / Bhujia Sev", ["bhujia", "bikaneri bhujia", "namkeen"], 568, 12.8, 42.0, 39.0, [p("handful", 25), p("small katori", 35), p("katori", 65), p("tbsp", 10)], "Haldiram's Bhujia nutrition label per 100 g", "label"),
    ("Haldiram's Moong Dal Namkeen", ["fried salted moong dal"], 472, 21.5, 49.0, 21.0, [p("handful", 25), p("small katori", 35), p("katori", 65)], "Haldiram's Salted Moong Dal label per 100 g", "label"),
    ("Lay's Classic Potato Chips", ["potato wafers", "lays packet"], 536, 6.5, 52.8, 33.5, [p("small pack", 25), p("medium pack", 50), p("handful", 15)], "Potato chips nutrition label per 100 g", "label"),
    ("Kurkure Masala Munch", ["kurkure"], 548, 6.0, 55.0, 34.0, [p("small pack", 30), p("medium pack", 55), p("handful", 20)], "Corn puff snack nutrition label per 100 g", "label"),
    ("Dark Chocolate (70% Cocoa, Amul Dark)", ["amul dark chocolate", "bitter chocolate"], 546, 7.8, 46.0, 37.0, [p("square", 8), p("bar", 40)], "70% dark chocolate label per 100 g", "label"),
    ("Dairy Milk Chocolate (Cadbury)", ["milk chocolate"], 532, 7.5, 57.5, 29.5, [p("small bar", 13), p("bar", 40), p("square", 5)], "Cadbury Dairy Milk nutrition label per 100 g", "label"),
    ("Tomato Ketchup (Kissan / Maggi)", ["tomato sauce"], 118, 1.2, 28.0, 0.2, [p("sachet", 8), p("tbsp", 15)], "Tomato ketchup nutrition label per 100 g", "label"),
    ("Mixed Fruit Jam (Kissan)", ["bread jam"], 276, 0.3, 68.5, 0.1, [p("tsp", 7), p("tbsp", 20)], "Mixed fruit jam nutrition label per 100 g", "label"),
    ("Indian Pickle (Mango / Mixed Achar)", ["aam ka achar", "mango pickle", "oorugai"], 238, 2.2, 14.5, 19.2, [p("tsp", 6), p("tbsp", 15)], "Oil-cured Indian mango pickle label per 100 g", "label"),
    ("Tender Coconut Water (Natural / Packaged)", ["nariyal pani", "elaneer"], 19, 0.7, 3.7, 0.2, [p("coconut", 200), p("glass", 200)], "Pure tender coconut water per 100 ml", "label"),
    ("Bournvita / Horlicks Powder", ["health drink mix"], 384, 7.5, 84.0, 2.0, [p("tbsp", 10), p("tsp", 5)], "Malted drink mix dry powder label per 100 g", "label"),
    ("Mayonnaise (Eggless Veg Mayo)", ["veg mayo"], 388, 0.8, 12.5, 37.5, [p("tsp", 5), p("tbsp", 15)], "Eggless mayonnaise nutrition label per 100 g", "label"),
]


# Changes to seeded foods since the seed, oldest first: the seq of the food
# in the seed, the fields that changed, and the seq the server gave the row.
LATER_FIXES: list[dict[str, object]] = [
    # 20261126094131_fix_food_229_name.sql: the name started with a space.
    {"seed_seq": 229, "name": "Bharwa Baingan / Mirchi ka Salan", "seq": 407},
    # MORE_FOODS_MIGRATION: plain paratha was hard to find, and dishes made
    # of countable things are counted by them, as people eat them.
    {
        "seed_seq": 132,
        "name": "Plain Paratha (Tawa / Triangle)",
        "aliases": ["plain paratha", "sada paratha", "sada parantha", "plain parantha", "tawa paratha", "triangle paratha", "parotta home"],
        "seq": 408,
    },
    {
        "seed_seq": 241,
        "portions": [p("egg + gravy", 100), p("katori", 150), p("bowl", 220)],
        "assumption": "Boiled eggs in home onion-tomato masala gravy; 1 egg with its gravy is about 100 g",
        "seq": 409,
    },
    {
        "seed_seq": 239,
        "portions": [p("egg", 70), p("katori", 140), p("plate", 200)],
        "assumption": "Eggs scrambled with onion, tomato and 2.5 g oil per egg; about 70 g per egg",
        "seq": 410,
    },
    {"seed_seq": 237, "portions": [p("egg", 60), p("omelette (2 eggs)", 120)], "seq": 411},
    {"seed_seq": 238, "portions": [p("egg white", 40), p("omelette (3 whites)", 120)], "seq": 412},
    {"seed_seq": 246, "portions": [p("katori", 150), p("small piece + gravy", 60), p("medium piece + gravy", 90), p("large piece + gravy", 130), p("bowl", 200)], "seq": 413},
    {"seed_seq": 248, "portions": [p("katori", 150), p("small piece + gravy", 50), p("medium piece + gravy", 75), p("large piece + gravy", 110), p("bowl", 200)], "seq": 414},
    {"seed_seq": 255, "portions": [p("katori", 150), p("small piece + gravy", 50), p("medium piece + gravy", 80), p("large piece + gravy", 120), p("bowl", 200)], "seq": 415},
    {"seed_seq": 252, "portions": [p("katori", 150), p("small piece + gravy", 80), p("medium piece + gravy", 110), p("large piece + gravy", 150), p("bowl", 200)], "seq": 416},
    {"seed_seq": 213, "portions": [p("katori", 150), p("potato + gravy", 60), p("bowl", 250)], "seq": 417},
    {"seed_seq": 247, "portions": [p("katori", 150), p("small piece", 40), p("medium piece", 60), p("large piece", 90), p("bowl", 200)], "seq": 418},
    {"seed_seq": 249, "portions": [p("katori", 150), p("small piece + gravy", 60), p("medium piece + gravy", 90), p("large piece + gravy", 130), p("bowl", 200)], "seq": 419},
    {
        "seed_seq": 244,
        "portions": [p("leg piece", 110), p("drumstick", 50), p("wing", 30), p("quarter", 150), p("half bird", 300)],
        "assumption": "Edible tandoori chicken meat marinated in curd and spices; a leg piece gives about 110 g",
        "seq": 420,
    },
    {"seed_seq": 129, "aliases": ["makke ki roti", "makke di roti", "makki di roti", "corn roti"], "seq": 421},
    {"seed_seq": 231, "aliases": ["mustard greens saag", "sarson da saag", "saag"], "seq": 422},
]

# The migration that made the fixes above marked MORE_FOODS_MIGRATION and
# added ADDED_FOODS. Supabase records it under the time it was applied.
MORE_FOODS_MIGRATION = "20261127222516_more_foods.sql"


def sizes(noun: str, medium: float, small: float, large: float) -> list[dict[str, object]]:
    """A bread in the sizes people make it. Medium comes first, as the one
    the logger starts on."""
    return [p(f"medium {noun}", medium), p(f"small {noun}", small), p(f"large {noun}", large)]


# BREAD_SIZES_MIGRATION: breads are counted by the bread ("2 parathas", not
# "2 pieces"), in a small, medium or large size, and snacks and sweets by
# their own name ("2 samosas"). The medium size is the old piece. These are
# keyed by "food", the number at the end of the food's id, which is the
# seed's seq for seeded foods and ADDED_FIRST_ID up for added ones.
LATER_FIXES += [
    {"food": 121, "portions": sizes("roti", 40, 30, 50), "seq": 544},
    {"food": 122, "portions": sizes("chapati", 44, 34, 55), "seq": 545},
    {"food": 123, "portions": sizes("roti", 65, 50, 80), "seq": 546},
    {"food": 124, "portions": sizes("roti", 70, 55, 85), "seq": 547},
    {"food": 125, "portions": sizes("roti", 65, 45, 90), "seq": 548},
    {"food": 126, "portions": sizes("roti", 60, 45, 80), "seq": 549},
    {"food": 127, "portions": sizes("roti", 65, 50, 85), "seq": 550},
    {"food": 128, "portions": sizes("roti", 60, 45, 80), "seq": 551},
    {"food": 129, "portions": sizes("roti", 65, 50, 85), "seq": 552},
    {"food": 130, "portions": sizes("roti", 55, 45, 75), "seq": 553},
    {"food": 131, "portions": sizes("roti", 42, 32, 55), "seq": 554},
    {
        "food": 132,
        # Made square or triangle; the name doesn't pick one.
        "name": "Plain Paratha (Tawa)",
        "aliases": ["plain paratha", "sada paratha", "sada parantha", "plain parantha", "tawa paratha", "square paratha", "triangle paratha", "tikona paratha", "parotta home"],
        "portions": sizes("paratha", 60, 45, 80),
        "seq": 555,
    },
    {"food": 133, "portions": sizes("paratha", 100, 75, 140), "seq": 556},
    {"food": 134, "portions": sizes("paratha", 110, 80, 150), "seq": 557},
    {"food": 135, "portions": sizes("paratha", 100, 75, 140), "seq": 558},
    {"food": 136, "portions": sizes("paratha", 70, 50, 95) + [p("thepla", 45)], "seq": 559},
    {"food": 137, "portions": sizes("paratha", 100, 75, 140), "seq": 560},
    {"food": 138, "portions": sizes("paratha", 95, 70, 130), "seq": 561},
    {"food": 139, "portions": sizes("paratha", 95, 70, 130), "seq": 562},
    {"food": 140, "portions": sizes("paratha", 115, 90, 150), "seq": 563},
    {"food": 141, "portions": sizes("paratha", 80, 60, 110), "seq": 564},
    {"food": 142, "portions": sizes("puri", 30, 20, 45), "seq": 565},
    {"food": 143, "portions": sizes("bhatura", 80, 60, 110), "seq": 566},
    {"food": 144, "portions": sizes("naan", 90, 70, 120), "seq": 567},
    {"food": 145, "portions": sizes("naan", 100, 80, 130), "seq": 568},
    {"food": 146, "portions": sizes("kulcha", 110, 85, 140), "seq": 569},
    {"food": 273, "portions": sizes("uttapam", 110, 80, 150), "seq": 570},
    {"food": 296, "portions": [p("puri", 20), p("plate", 120)], "seq": 571},
    {"food": 297, "portions": sizes("samosa", 80, 50, 110), "seq": 572},
    {"food": 299, "portions": [p("bread pakora", 95)], "seq": 573},
    {"food": 301, "portions": [p("vada pav", 115)], "seq": 574},
    {"food": 304, "portions": [p("tikki", 60)], "seq": 575},
    {"food": 325, "portions": [p("gulab jamun", 45)], "seq": 576},
    {"food": 407, "portions": sizes("paratha", 70, 50, 95), "seq": 577},
    {"food": 408, "portions": sizes("poli", 75, 55, 100), "seq": 578},
    {"food": 409, "portions": sizes("thalipeeth", 80, 60, 110), "seq": 579},
    {"food": 410, "portions": sizes("roti", 70, 50, 95), "seq": 580},
    {"food": 452, "portions": [p("kachori", 50)], "seq": 581},
    {"food": 453, "portions": [p("mathri", 15), p("handful", 30)], "seq": 582},
    {"food": 454, "portions": [p("khakhra", 20)], "seq": 583},
    {"food": 458, "portions": [p("dabeli", 120)], "seq": 584},
    {"food": 459, "portions": [p("vada", 60)], "seq": 585},
    {"food": 461, "portions": [p("bajji", 45)], "seq": 586},
    {"food": 462, "portions": [p("jalebi", 25), p("plate (100 g)", 100)], "seq": 587},
    {"food": 463, "portions": [p("rasgulla", 40)], "seq": 588},
    {"food": 473, "portions": [p("peda", 25)], "seq": 589},
    {"food": 497, "portions": sizes("kulcha", 90, 70, 115), "seq": 590},
    {"food": 522, "portions": [p("malpua", 50)], "seq": 591},
]

BREAD_SIZES_MIGRATION = "20261128192107_bread_sizes.sql"

# BREAD_OMELETTE_MIGRATION: "Boiled Egg / Omelette Bread Toast" is a bread
# omelette, two eggs and two slices, and its name led people to it when they
# meant a boiled egg. It's named for what it is, and counted by itself.
LATER_FIXES += [
    {
        "food": 307,
        "name": "Bread Omelette (2 Eggs, 2 Slices)",
        "aliases": ["bread omelette", "bread omlet", "anda bread", "bread anda", "egg toast", "omelette toast"],
        "portions": [p("bread omelette", 170)],
        "seq": 592,
    },
]

BREAD_OMELETTE_MIGRATION = "20261129173725_bread_omelette.sql"

# MORE_DISHES_MIGRATION, first part: changes to foods already here. "add" and
# "drop" are names people type for a food, added to or taken off its list.
#
# Eggs have one page in the app that asks how many there were, so no name
# says "2 Eggs" any more. The omelette now has the numbers that page works
# out for the same one, and the notes say how much oil is really counted:
# without that, picking "home style" oil added it a second time.
_EGGS: list[dict[str, object]] = [
    {"food": 235, "name": "Boiled Egg", "add": ["boiled whole egg"], "assumption": "Hard-boiled whole chicken egg, peeled"},
    {"food": 236, "assumption": "Hard-boiled egg white only, yolk removed"},
    {
        "food": 237,
        "name": "Masala Omelette",
        "kcal_per_100g": 167.0,
        "protein_g_per_100g": 11.0,
        "carbs_g_per_100g": 3.9,
        "fat_g_per_100g": 11.8,
        "assumption": "2 eggs whisked with onion, tomato, green chilli and coriander, in 1 tsp oil",
    },
    {"food": 238, "name": "Egg White Omelette", "assumption": "3 egg whites with vegetables, in 1 tsp oil"},
    {
        "food": 239,
        "name": "Egg Bhurji",
        "add": ["anda bhurji"],
        "assumption": "Eggs scrambled with onion, tomato and 1 tsp oil per egg; about 70 g per egg",
    },
    {
        "food": 240,
        "name": "Fried Egg",
        "drop": ["fried egg"],
        "add": ["half fry", "sunny side up egg"],
        "assumption": "1 egg fried in about 1 tsp oil",
    },
    {
        "food": 241,
        "name": "Egg Curry",
        "add": ["anda curry", "anda tari"],
        "assumption": "Boiled eggs in home onion-tomato gravy with 1 tsp oil per egg; 1 egg with its gravy is about 100 g",
    },
    {
        "food": 307,
        "name": "Bread Omelette",
        "drop": ["bread omelette"],
        "assumption": "2 eggs made into an omelette in 1 tsp oil, with 2 slices of bread",
    },
]

# The app asks how much oil a dish had when its note names oil, ghee or butter,
# or says there's none. These had oil in their numbers that the note left out...
_OIL_NOTES: dict[int, str] = {
    141: "Layered flour dough pan-roasted with 2 tsp ghee or oil",
    165: "Basmati rice layered with marinated chicken (~35% meat by weight), made with oil and ghee",
    166: "Basmati rice layered with spiced mutton pieces, made with oil and ghee",
    183: "Sour curd-besan gravy with 2 small fried besan pakoras per katori",
    185: "150 g steamed white rice + 150 g home-style rajma masala, made with 1 tsp oil",
    187: "150 g steamed white rice + 150 g home kadhi, with its oil tempering",
    188: "150 g steamed white rice + 150 g Punjabi chole, made with 1 tsp oil",
    198: "Paneer and green peas in home onion-tomato gravy made with oil",
    199: "Paneer, bell peppers and onion tossed in oil with kadai masala",
    201: "Paneer cubes marinated in hung curd, spices and a little oil, grilled",
    202: "Paneer seared in oil, tossed with capsicum, onion and soy-chilli sauce",
    213: "Baby potatoes fried, then simmered in spiced curd-tomato gravy",
    227: "Steamed besan dumplings in spiced curd gravy, with 1.5 tsp oil per katori",
    229: "Baby brinjals in peanut-sesame-coconut masala cooked in oil",
    244: "Edible tandoori chicken meat marinated in curd, spices and a little oil; a leg piece gives about 110 g",
    245: "Boneless chicken chunks marinated in hung curd and a little oil, skewered and roasted",
    247: "Semi-dry chicken tossed in oil with capsicum, onion and roasted spices",
    250: "Lean minced chicken cooked in oil with green peas and spices",
    255: "Bone-out mutton slow-cooked in oil with a spiced onion-curd gravy",
    256: "Minced chicken kebab grilled on a skewer, brushed with a little oil",
    278: "Moong dal chilla stuffed with 35 g grated paneer, cooked with a little oil",
    285: "Rolled besan-buttermilk sheets with a tadka of sesame and coconut",
    302: "Mashed vegetable bhaji cooked in butter, with 2 buttered ladi pavs",
    303: "Sprouted matki usal cooked in oil, with farsan and 2 ladi pavs",
    418: "1 katori (150 g) Punjabi chole with 2 fried bhature (160 g)",
    421: "Mixed vegetables and paneer in cashew-cream korma gravy made with oil",
    422: "Fenugreek leaves and peas in cream-cashew white gravy made with a little oil",
    430: "Chicken cooked in oil with an onion, curd and cashew korma gravy",
    432: "Boneless fish chunks marinated in curd, spices and a little oil, grilled",
    433: "Paratha fried in oil, wrapped around 1 egg, onion and sauces",
    434: "Paratha cooked in oil, wrapped around tikka chicken, onion and chutney",
    435: "Paratha cooked in oil, wrapped around paneer tikka, onion and chutney",
    494: "Wings marinated in curd, spices and a little oil, grilled; edible weight",
    496: "Minced mutton with spices on a skewer, grilled and brushed with a little oil",
    497: "Leavened maida flatbread with a little oil in it, cooked on tawa or tandoor",
    504: "Vegetables cooked with moong dal and coconut, with a small tadka",
    507: "Grilled paneer in spiced onion-tomato-cream gravy made with oil",
    509: "Baked rice-lentil batter cake with lauki and sesame, made with oil",
    511: "Wheat dumplings simmered in sweet-sour toor dal with a small tadka",
    # ...and these are eaten without any, so there's nothing to ask.
    281: "Fresh coriander, mint, green chilli and lemon",
    286: "Steamed moong sprouts tossed with onion, tomato, cucumber and lemon",
    287: "Boiled kala chana with chopped onion, tomato, cucumber and lemon",
    292: "Home curd whisked with grated cucumber, tomato and roasted jeera",
}

# Names that belong to another food: to one of the new dishes, or, for a
# vegetable's plain name, to the dish people cook of it. "Bhindi" with a meal
# is bhindi masala, not raw okra.
_NAMES_MOVED: dict[int, str] = {
    23: "vrat ke chawal",
    56: "gosht",
    71: "keerai; palak",
    72: "methi bhaji",
    73: "gobhi; gobi",
    74: "band gobhi",
    76: "bhindi; bhendi",
    77: "baingan",
    78: "lauki; ghiya; dudhi",
    79: "tori; turai",
    80: "karela",
    82: "beans; farasbi",
    83: "mushroom",
    85: "kaddu; sitaphal sabzi",
    87: "kacha kela",
    150: "masala bhat",
    157: "sambar sadam",
    209: "sukhe aloo",
    220: "parwal aloo; kundru sabzi",
    224: "gawar phali",
    247: "pepper chicken dry",
    252: "macher jhol",
    255: "kosha mangsho",
    268: "mysore masala dosa",
    326: "boondi ladoo; motichoor ladoo",
    402: "bread jam",
    417: "maa ki dal",
    423: "batata bhaji",
    435: "veg frankie",
    462: "imarti",
    499: "puttu kadala",
}

# More names people type for foods already here.
_MORE_NAMES: dict[int, str] = {
    50: "masala chaas; neer mor",
    64: "shakarkandi chaat",
    65: "onion salad; laccha pyaz",
    84: "roasted corn; corn on the cob",
    123: "khamiri roti",
    135: "patta gobhi paratha",
    141: "ceylon parotta; pudina paratha",
    146: "chur chur naan",
    149: "bagara rice",
    153: "soya biryani",
    165: "hyderabadi biryani; lucknowi biryani; kolkata biryani; dum biryani",
    177: "dal bukhara; dal maharani",
    178: "moong masoor dal",
    186: "dal rice",
    207: "aloo gobhi ki sabzi; aloo gobi masala; gobi aloo",
    208: "aloo mutter; aloo matar ki sabzi",
    214: "bhindi ki sabzi; bhindi do pyaza; okra",
    215: "ringan no olo",
    216: "baingan ki sabzi",
    217: "ghiya ki sabzi; lauki tamatar",
    219: "nenua; gilki; torai",
    222: "patta gobhi; patta gobhi ki sabzi; bandh gobhi; cabbage sabzi",
    223: "sabzi; sabji; mix vegetable",
    225: "mushroom ki sabzi; kadai mushroom",
    227: "gatte ki kadhi; gatte ki sabzi",
    229: "bagara baingan; bharli vangi",
    245: "hariyali tikka",
    246: "chicken curry; chicken masala; chicken gravy",
    247: "chicken kosha; bhuna chicken; achari chicken",
    252: "kerala fish curry; meen curry",
    255: "mutton do pyaza; mutton masala",
    257: "aloo poha",
    264: "thatte idli; kanchipuram idli",
    265: "oats idli",
    279: "oats dosa",
    292: "onion raita; lauki raita; pudina raita; aloo raita; kheera raita; mix raita; bathua raita; pachadi",
    297: "aloo samosa",
    298: "palak pakora",
    313: "coffee; nescafe",
    317: "shikanji; lime soda",
    325: "pantua; langcha",
    395: "sev; ratlami sev",
    397: "chips",
    403: "nimbu achar; mirchi achar; garlic pickle",
    423: "aloor torkari",
    424: "gobhi ki sabzi; gobhi masala",
    425: "gajar ki sabzi",
    426: "arbi ki sabzi",
    427: "echor",
    428: "kumhra",
    446: "veg pizza; paneer pizza",
    453: "namak pare; nimki",
    463: "rajbhog",
    467: "khoya barfi; pista barfi",
    473: "mathura peda; dharwad peda; palkova",
    510: "gathiya; ganthiya",
    517: "lonavala chikki",
}


# The food meant by a plain word: "dal" at home is toor dal with a tadka, and
# "tea" is chai with milk.
_PLAIN_WORDS: dict[int, str] = {
    44: "milk; doodh",
    61: "ghee",
    117: "sugar",
    132: "paratha; parantha",
    142: "poori",
    144: "naan; nan",
    147: "rice; chawal; white rice; steamed rice",
    150: "pulao; veg pulao",
    154: "khichdi",
    169: "dal; daal; dal tadka; toor dal",
    172: "moong dal",
    174: "masoor dal",
    176: "chana dal",
    180: "huli",
    183: "kadhi; kadhi pakora",
    184: "rajma",
    190: "kala chana",
    214: "bhindi; bhendi",
    215: "baingan",
    217: "lauki; ghiya; dudhi",
    219: "tori; turai",
    221: "karela",
    222: "band gobhi",
    224: "beans; farasbi",
    225: "mushroom; matar mushroom",
    233: "kacha kela",
    252: "fish",
    255: "mutton; gosht",
    257: "poha",
    258: "upma",
    267: "dosa; plain dosa",
    273: "uttapam",
    275: "vada; vadai",
    281: "chutney; green chutney",
    283: "tomato chutney; tamatar ki chutney",
    291: "salad",
    293: "raita",
    298: "pakora; pakoda; bhajiya",
    305: "sandwich; veg sandwich",
    309: "maggi",
    311: "chai; tea; milk tea; doodh wali chai",
    318: "lassi",
    322: "kheer; payasam",
    323: "halwa; suji halwa",
    326: "ladoo; laddu",
    337: "cheese; cheese slice",
    339: "butter",
    351: "whey; whey protein; protein",
    383: "bread; white bread",
    384: "pav; ladi pav",
    385: "papad",
    389: "biscuit; biscuits",
    402: "jam",
    403: "pickle; achar",
    424: "gobhi; gobi",
    428: "kaddu",
    440: "noodles",
    447: "burger",
    451: "pasta",
    476: "juice",
    479: "kesar milk; kesar doodh",
    489: "cream; malai; fresh cream",
}


def _more_dishes_fixes() -> list[dict[str, object]]:
    """The changes above, one for each food, numbered on from 592."""
    fixes = {int(fix["food"]): dict(fix) for fix in _EGGS}  # type: ignore[call-overload]
    for number, note in _OIL_NOTES.items():
        fixes.setdefault(number, {"food": number})["assumption"] = note
    for number, names in _NAMES_MOVED.items():
        fixes.setdefault(number, {"food": number})["drop"] = names.split("; ")
    for more in (_MORE_NAMES, _PLAIN_WORDS):
        for number, names in more.items():
            fix = fixes.setdefault(number, {"food": number})
            fix["add"] = [*fix.get("add", []), *names.split("; ")]  # type: ignore[misc]
    return [{**fixes[number], "seq": 593 + i} for i, number in enumerate(sorted(fixes))]


MORE_DISHES_FIXES = _more_dishes_fixes()
LATER_FIXES += MORE_DISHES_FIXES

# MORE_DISHES_MIGRATION, second part: the foods in dish_recipes.py, numbered
# on from the last food and the last change.
MORE_DISHES_FIRST_ID = 528
MORE_DISHES_FIRST_SEQ = 593 + len(MORE_DISHES_FIXES)
MORE_DISHES_MIGRATION = "20261224131023_more_dishes.sql"


def _mix(parts: list[tuple[str, float]]) -> tuple[float, float, float, float]:
    """Per 100 g of a plate made of cooked dishes, by weight: kcal, protein,
    carbs and fat."""
    rows = {row[0]: row for row in COOKED_DISHES}
    total = sum(grams for _, grams in parts)
    return tuple(  # type: ignore[return-value]
        round(sum(rows[name][i] * grams for name, grams in parts) / total, 1)
        for i in (2, 3, 4, 5)
    )


_CHOLE_BHATURE = _mix([("Punjabi Chole / Chana Masala", 150), ("Bhatura", 160)])

# Foods added after the seed, in the order MORE_FOODS_MIGRATION inserts
# them. Their ids carry on from the seed's (407 up), and the server numbers
# them after the fixes (ADDED_FIRST_SEQ up). Same tuple as the seed's.
ADDED_FIRST_ID = 407
ADDED_FIRST_SEQ = 423
ADDED_FOODS: list[tuple] = [
    # Breads
    ("Ajwain Paratha", ["ajwain parantha", "carom paratha"], 305, 8.4, 47.0, 9.2, [p("piece", 70)], "Whole wheat atta with ajwain, cooked on tawa with 1 tsp ghee or oil", "recipe"),
    ("Puran Poli", ["puranpoli", "obbattu", "holige", "bobbatlu"], 292, 7.2, 52.0, 6.2, [p("piece", 75)], "Wheat flatbread stuffed with sweet chana dal and jaggery, 1 tsp ghee", "recipe"),
    ("Thalipeeth", ["bhajani thalipeeth"], 232, 7.6, 32.0, 8.2, [p("piece", 80)], "Multigrain bhajani flour flatbread with onion, cooked with 1 tsp oil", "recipe"),
    ("Akki Roti", ["rice roti", "akki rotti"], 218, 3.9, 38.5, 5.4, [p("piece", 70)], "Rice flour flatbread with onion and coriander, 1 tsp oil", "recipe"),
    ("Neer Dosa", ["neer dose", "rice crepe"], 148, 2.4, 28.5, 2.6, [p("dosa", 50)], "Thin rice-batter crepe with a smear of oil", "recipe"),
    ("Set Dosa", ["sponge dosa"], 182, 4.2, 30.5, 4.6, [p("dosa", 70)], "Soft thick rice-urad dosa cooked with 0.5 tsp oil", "recipe"),
    ("Baati (with Ghee)", ["bati", "dal baati"], 382, 8.2, 52.0, 15.6, [p("baati", 60)], "Baked whole wheat dough ball dipped in 1 tsp ghee", "recipe"),
    ("Litti (Sattu Stuffed)", ["litti chokha", "litti"], 292, 9.6, 45.0, 8.0, [p("litti", 70)], "Baked wheat ball stuffed with spiced sattu, brushed with ghee", "recipe"),
    # Rice
    ("Ghee Rice", ["neichoru", "nei choru"], 186, 2.8, 27.5, 7.2, RICE_BOWL, "Basmati rice cooked with whole spices and 1.5 tsp ghee per katori", "recipe"),
    ("Coconut Rice", ["thengai sadam", "kobbari annam"], 192, 3.0, 27.0, 7.9, RICE_BOWL, "Cooked rice tossed with grated coconut, tempering and 1 tsp oil", "recipe"),
    # Dals, curries and sabzis
    ("Dhuli Urad Dal (Home Style)", ["urad dal", "maa ki dal", "white urad dal"], 122, 6.8, 15.2, 3.7, KATORI, "Split urad dal cooked with onion-tomato tadka and 1 tsp ghee", "recipe"),
    ("Chole Bhature (Plate)", ["chole bhature", "chhole bhature"], *_CHOLE_BHATURE, [p("plate (2 bhature)", 310)], "1 katori (150 g) Punjabi chole with 2 bhature (160 g)", "recipe"),
    ("Malai Kofta", ["malai kofta curry"], 212, 5.0, 14.5, 15.0, [p("kofta + gravy", 90), p("katori", 150), p("bowl", 250)], "Fried paneer-potato koftas in cashew-cream tomato gravy", "recipe"),
    ("Lauki Kofta Curry", ["ghiya kofta", "veg kofta curry"], 148, 3.6, 12.5, 9.4, [p("kofta + gravy", 80), p("katori", 150), p("bowl", 250)], "Fried bottle gourd and besan koftas in onion-tomato gravy", "recipe"),
    ("Navratan Korma", ["navratna korma", "veg korma"], 162, 4.0, 12.0, 11.0, GRAVY, "Mixed vegetables and paneer in cashew-cream korma gravy", "recipe"),
    ("Methi Matar Malai", ["methi malai matar"], 176, 5.0, 10.5, 12.8, GRAVY, "Fenugreek leaves and peas in cream-cashew white gravy", "recipe"),
    ("Aloo Tamatar ki Sabzi (Tari)", ["aloo tamatar", "aloo ki sabzi", "aloo rassa", "batata bhaji"], 86, 1.8, 12.4, 3.3, GRAVY, "Potatoes in thin tomato gravy with 1 tsp oil per katori", "recipe"),
    ("Gobi Matar / Gobi Masala", ["gobhi matar", "gobi masala", "phool gobi sabzi"], 96, 3.2, 9.0, 5.4, DRY_SABZI, "Cauliflower and peas cooked dry with spices and 1 tsp oil", "recipe"),
    ("Gajar Matar", ["gajar matar sabzi", "carrot peas"], 86, 2.8, 10.2, 3.8, DRY_SABZI, "Carrots and peas cooked with spices and 1 tsp oil", "recipe"),
    ("Arbi Masala / Fry", ["arbi", "arvi", "colocasia", "seppankizhangu"], 142, 2.0, 20.5, 5.8, DRY_SABZI, "Boiled colocasia roasted with ajwain, spices and 1.5 tsp oil", "recipe"),
    ("Kathal ki Sabzi", ["jackfruit sabzi", "kathal masala", "raw jackfruit curry"], 118, 2.2, 15.5, 5.2, DRY_SABZI, "Raw jackfruit cooked with onion-tomato masala and 1 tsp oil", "recipe"),
    ("Kaddu ki Sabzi (Khatta Meetha)", ["pumpkin sabzi", "petha sabzi", "sitaphal sabzi"], 78, 1.2, 11.6, 3.0, DRY_SABZI, "Pumpkin cooked with methi seeds, a little jaggery and 1 tsp oil", "recipe"),
    # Chicken, mutton, fish and eggs
    ("Chicken 65", ["chicken sixty five"], 252, 20.5, 9.5, 14.8, [p("piece", 20), p("katori", 120), p("plate", 180)], "Boneless chicken marinated in curd and spices, deep fried, tossed with curry leaves", "recipe"),
    ("Chicken Korma", ["murgh korma", "chicken kurma"], 202, 15.2, 6.2, 13.0, [p("katori", 150), p("small piece + gravy", 60), p("medium piece + gravy", 90), p("large piece + gravy", 130), p("bowl", 200)], "Chicken in onion, curd and cashew korma gravy", "recipe"),
    ("Mutton Keema", ["keema", "kheema", "gosht keema"], 212, 17.0, 5.2, 13.8, [p("katori", 150), p("plate", 200)], "Minced mutton cooked with onion, tomato, peas and 1 tsp oil", "recipe"),
    ("Fish Tikka / Tandoori Fish", ["tandoori fish", "fish tikka"], 158, 23.0, 3.0, 6.0, [p("piece", 40), p("plate", 160)], "Boneless fish chunks marinated in curd and spices, grilled", "recipe"),
    ("Egg Roll (Kolkata Style)", ["anda roll", "egg kathi roll"], 248, 8.6, 26.0, 12.2, [p("roll", 180)], "Paratha wrapped around 1 egg, onion and sauces", "recipe"),
    ("Chicken Kathi Roll", ["chicken roll", "chicken frankie", "chicken wrap"], 236, 12.4, 24.0, 10.0, [p("roll", 200)], "Paratha wrap with tikka chicken, onion and chutney", "recipe"),
    ("Paneer Kathi Roll / Frankie", ["paneer roll", "paneer frankie", "veg frankie"], 248, 9.2, 26.0, 11.8, [p("roll", 190)], "Paratha wrap with paneer tikka, onion and chutney", "recipe"),
    ("Chicken Shawarma", ["shawarma", "chicken shawarma roll"], 232, 13.0, 22.0, 10.2, [p("roll", 220), p("plate", 300)], "Pita or rumali wrap with grilled chicken, garlic mayo and salad", "recipe"),
    ("Chicken Momos (Steamed)", ["chicken momo", "chicken dumplings"], 190, 10.0, 22.0, 6.8, [p("momo", 25), p("plate (6)", 150)], "Maida wrappers with minced chicken and onion, steamed", "recipe"),
    ("Veg Momos (Steamed)", ["veg momo", "veg dumplings", "momos"], 158, 4.4, 26.0, 4.0, [p("momo", 25), p("plate (6)", 150)], "Maida wrappers with cabbage and carrot, steamed", "recipe"),
    ("Fried Momos (Veg)", ["fried momo"], 258, 4.6, 28.0, 14.0, [p("momo", 28), p("plate (6)", 170)], "Veg momos deep fried", "recipe"),
    # Indo-Chinese and fast food
    ("Veg Hakka Noodles / Chowmein", ["chowmein", "chow mein", "veg noodles", "hakka noodles"], 166, 4.0, 26.0, 5.2, [p("plate", 250), p("katori", 150)], "Boiled noodles stir-fried with vegetables, soy and oil", "recipe"),
    ("Chicken Hakka Noodles", ["chicken chowmein", "chicken noodles"], 176, 8.6, 23.0, 5.6, [p("plate", 250), p("katori", 150)], "Noodles stir-fried with shredded chicken, vegetables and soy", "recipe"),
    ("Veg Manchurian (Gravy)", ["manchurian", "veg manchurian"], 148, 3.0, 16.0, 8.0, [p("ball + gravy", 50), p("katori", 150)], "Fried cabbage-carrot balls in soy-garlic gravy", "recipe"),
    ("Gobi Manchurian (Dry)", ["gobhi manchurian", "cauliflower manchurian"], 218, 4.0, 22.5, 12.5, [p("katori", 120), p("plate", 180)], "Batter-fried cauliflower tossed in soy-chilli sauce", "recipe"),
    ("Chilli Chicken (Dry)", ["chilli chicken"], 212, 17.0, 9.0, 12.0, [p("katori", 150), p("piece", 25)], "Batter-fried chicken tossed with capsicum, onion and soy-chilli sauce", "recipe"),
    ("Veg Spring Roll", ["spring roll"], 248, 4.2, 30.0, 12.4, [p("roll", 45)], "Fried pastry roll with cabbage and carrot", "recipe"),
    ("Margherita Pizza", ["pizza", "cheese pizza"], 262, 11.0, 32.0, 9.8, [p("slice", 70), p("regular pizza (4 slices)", 280)], "Medium crust with tomato sauce and mozzarella", "recipe"),
    ("Veg Burger (Aloo Tikki)", ["aloo tikki burger", "veg burger"], 242, 6.0, 33.0, 9.4, [p("burger", 150)], "Bun with fried potato patty, mayo and salad", "recipe"),
    ("Chicken Burger", ["crispy chicken burger"], 248, 12.0, 24.0, 11.6, [p("burger", 180)], "Bun with fried chicken patty, mayo and salad", "recipe"),
    ("French Fries", ["fries", "finger chips", "potato fries"], 312, 3.4, 41.0, 15.0, [p("small", 80), p("medium", 115), p("katori", 70)], "Deep-fried potato strips, fast-food style (USDA FDC)", "usda_fdc"),
    ("White Sauce Pasta", ["alfredo pasta", "white pasta"], 176, 5.6, 22.0, 7.2, [p("bowl", 250), p("plate", 300)], "Penne in milk, butter and flour sauce with vegetables and cheese", "recipe"),
    ("Red Sauce Pasta (Indian Style)", ["red pasta", "masala pasta", "arrabbiata"], 150, 4.6, 24.0, 4.0, [p("bowl", 250), p("plate", 300)], "Penne in tomato-onion sauce with vegetables and 1 tsp oil", "recipe"),
    # Snacks
    ("Moong Dal Kachori", ["kachori", "khasta kachori", "dal kachori"], 412, 8.8, 45.0, 21.6, [p("piece", 50)], "Maida pastry stuffed with spiced moong dal, deep fried", "recipe"),
    ("Mathri", ["mathiya", "namak para"], 482, 8.0, 52.0, 27.0, [p("piece", 15), p("handful", 30)], "Flaky maida and ajwain crackers, deep fried", "recipe"),
    ("Khakhra (Plain)", ["khakra", "gujarati khakhra"], 405, 11.5, 64.0, 11.6, [p("piece", 20)], "Thin wheat cracker roasted with a little oil", "recipe"),
    ("Murukku / Chakli", ["chakli", "murukku", "chakri"], 518, 8.6, 57.0, 28.4, [p("piece", 15), p("handful", 30)], "Rice and urad flour spirals, deep fried", "recipe"),
    ("Banana Chips (Kerala)", ["kele ke chips", "nendran chips"], 519, 2.3, 58.4, 33.6, [p("handful", 30), p("katori", 50)], "Raw banana slices fried in coconut oil (USDA FDC)", "usda_fdc"),
    ("Sev Puri / Dahi Puri / Papdi Chaat", ["sev puri", "dahi puri", "papdi chaat"], 218, 5.0, 30.0, 8.8, [p("plate", 150)], "Crisp puris with potato, chutneys, curd and sev", "recipe"),
    ("Dabeli", ["kutchi dabeli"], 246, 5.6, 37.0, 8.4, [p("piece", 120)], "Pav stuffed with sweet-spicy potato, peanuts and chutneys", "recipe"),
    ("Aloo Bonda / Batata Vada", ["batata vada", "aloo bonda", "potato bonda"], 246, 4.6, 30.0, 12.0, [p("piece", 60)], "Spiced potato balls in besan batter, deep fried", "recipe"),
    ("Paneer Pakora", ["paneer pakoda"], 292, 12.4, 15.0, 20.2, [p("piece", 35)], "Paneer slices in besan batter, deep fried", "recipe"),
    ("Mirchi Bajji", ["mirchi pakora", "mirapakaya bajji"], 232, 4.6, 22.0, 14.0, [p("piece", 45)], "Large green chillies in besan batter, deep fried", "recipe"),
    # Sweets
    ("Jalebi", ["jilebi", "imarti"], 382, 2.6, 64.0, 13.2, [p("piece", 25), p("plate (100 g)", 100)], "Fried maida batter spirals soaked in sugar syrup", "recipe"),
    ("Rasgulla", ["rosogolla", "rasagola"], 186, 4.4, 37.6, 2.2, [p("piece", 40)], "Chhena balls in sugar syrup, drained weight", "recipe"),
    ("Rasmalai", ["ras malai"], 232, 7.0, 28.0, 10.2, [p("piece + rabdi", 60)], "Chhena discs in sweetened reduced milk", "recipe"),
    ("Kaju Katli", ["kaju barfi", "cashew barfi"], 470, 9.0, 60.0, 21.6, [p("piece", 12)], "Cashew and sugar fudge, about half cashew", "recipe"),
    ("Motichoor Ladoo", ["boondi ladoo", "motichur laddu"], 412, 5.4, 55.0, 19.0, [p("ladoo", 40)], "Fried besan boondi bound with sugar syrup and ghee", "recipe"),
    ("Milk Barfi / Khoya Burfi", ["barfi", "burfi", "mawa barfi"], 392, 9.0, 50.0, 17.4, [p("piece", 30)], "Khoya cooked with sugar", "recipe"),
    ("Mysore Pak", ["mysore paak"], 522, 6.0, 50.0, 33.6, [p("piece", 30)], "Besan cooked with sugar and plenty of ghee", "recipe"),
    ("Shrikhand", ["amrakhand", "kesar shrikhand"], 258, 7.0, 40.0, 7.8, [p("small katori", 80), p("katori", 120)], "Hung curd sweetened with sugar, saffron and cardamom", "recipe"),
    ("Kulfi", ["malai kulfi", "matka kulfi"], 212, 5.6, 24.0, 10.6, [p("stick", 70), p("matka", 100)], "Reduced whole milk with sugar, frozen", "recipe"),
    ("Vanilla Ice Cream", ["ice cream", "icecream"], 207, 3.5, 23.6, 11.0, [p("scoop", 65), p("cup", 100)], "Regular vanilla ice cream (USDA FDC)", "usda_fdc"),
    ("Sandesh", ["sondesh"], 332, 9.2, 44.0, 13.2, [p("piece", 35)], "Chhena kneaded with sugar", "recipe"),
    ("Peda", ["pedha", "doodh peda"], 402, 9.2, 52.0, 17.2, [p("piece", 25)], "Khoya cooked with sugar and cardamom", "recipe"),
    ("Moong Dal Halwa", ["moong ka halwa"], 422, 8.2, 45.0, 23.2, [p("small katori", 80), p("katori", 130)], "Moong dal roasted in ghee, cooked with milk and sugar", "recipe"),
    # Drinks
    ("Sugarcane Juice", ["ganne ka ras", "ganna juice", "kabbu juice"], 73, 0.2, 18.0, 0.1, [p("glass", 250)], "Fresh pressed sugarcane juice, no added sugar", "recipe"),
    ("Fresh Orange / Mosambi Juice", ["mosambi juice", "santra juice", "orange juice"], 45, 0.7, 10.4, 0.2, [p("glass", 250)], "Freshly squeezed orange or sweet lime juice, no sugar (USDA FDC)", "usda_fdc"),
    ("Mango Shake", ["mango milkshake", "aam shake"], 112, 2.8, 18.0, 3.2, [p("glass", 250)], "Ripe mango blended with whole milk and 1 tsp sugar", "recipe"),
    ("Haldi Doodh (Turmeric Milk)", ["haldi wala doodh", "golden milk", "turmeric latte"], 76, 3.2, 7.2, 3.6, [p("glass", 200), p("cup", 150)], "Whole milk with turmeric and 1 tsp sugar per glass", "recipe"),
    ("Badam Milk", ["badam doodh", "almond milk indian"], 116, 4.0, 14.0, 5.0, [p("glass", 200)], "Whole milk with ground almonds, saffron and sugar", "recipe"),
    ("Jaljeera", ["jal jeera"], 22, 0.2, 5.2, 0.1, [p("glass", 250)], "Cumin and mint drink with a little sugar and black salt", "recipe"),
    ("Cola / Soft Drink", ["coke", "pepsi", "thums up", "soda", "cold drink"], 42, 0.0, 10.6, 0.0, [p("can", 300), p("glass", 250), p("bottle", 600)], "Regular sugar-sweetened cola (label)", "label"),
    ("Mango Drink (Frooti / Maaza / Slice)", ["frooti", "maaza", "slice mango"], 64, 0.0, 16.0, 0.0, [p("tetra pack", 160), p("glass", 250), p("bottle", 600)], "Packaged mango drink (label)", "label"),
    # Fruits (USDA FDC)
    ("Strawberry", ["strawberries"], 32, 0.7, 7.7, 0.3, [p("katori", 150), p("piece", 12)], "Raw strawberries per 100 g (USDA FDC)", "usda_fdc"),
    ("Kiwi", ["kiwi fruit"], 61, 1.1, 14.7, 0.5, [p("piece", 70)], "Raw green kiwifruit per 100 g (USDA FDC)", "usda_fdc"),
    ("Litchi", ["lychee", "lichi"], 66, 0.8, 16.5, 0.4, [p("piece", 10), p("katori", 100)], "Raw litchi flesh per 100 g (USDA FDC)", "usda_fdc"),
    ("Custard Apple (Sitaphal)", ["sitaphal", "sharifa", "sugar apple"], 94, 2.1, 23.6, 0.3, [p("medium", 100)], "Raw sugar-apple pulp per 100 g (USDA FDC)", "usda_fdc"),
    ("Jamun", ["java plum", "naval pazham"], 60, 0.7, 15.6, 0.2, [p("katori", 100), p("piece", 5)], "Raw java plum per 100 g (USDA FDC)", "usda_fdc"),
    ("Plum (Aloo Bukhara)", ["aloo bukhara", "plum"], 46, 0.7, 11.4, 0.3, [p("piece", 66)], "Raw plum per 100 g (USDA FDC)", "usda_fdc"),
    # Dairy
    ("Fresh Cream (Amul, 25% Fat)", ["malai cream", "cooking cream", "amul fresh cream"], 246, 2.0, 3.2, 25.0, [p("tbsp", 15)], "Amul fresh cream, 25% fat (label)", "label"),
    ("Khoya / Mawa", ["mawa", "khoa"], 421, 14.6, 20.5, 31.2, [p("tbsp", 15), p("katori", 100)], "Whole milk reduced to solids", "recipe"),
    # 28 Nov: more chicken by the piece, and more of India's food.
    ("Chicken Fry (Home Style, Edible)", ["chicken fry", "kozhi varuval", "chicken roast"], 238, 22.0, 4.0, 15.0, [p("small piece", 40), p("medium piece", 60), p("large piece", 90), p("katori", 120)], "Bone-in chicken pan-fried with masala and 1 tbsp oil; edible weight", "recipe"),
    ("Chicken Lollipop", ["lollipop chicken", "drums of heaven"], 262, 18.0, 12.0, 15.8, [p("piece", 35), p("plate (6)", 210)], "Frenched chicken wings in spiced batter, deep fried; edible weight", "recipe"),
    ("Fried Chicken (Crispy, Edible)", ["kfc chicken", "crispy fried chicken", "broast"], 280, 20.0, 10.0, 18.0, [p("wing", 50), p("drumstick", 90), p("breast piece", 160)], "Bone-in chicken in seasoned flour, deep fried; edible weight with coating", "recipe"),
    ("Chicken Wings (Grilled / Tandoori)", ["tandoori wings", "chicken wings"], 210, 24.0, 2.0, 12.0, [p("wing", 30), p("plate (6)", 180)], "Wings marinated in curd and spices, grilled; edible weight", "recipe"),
    ("Malai / Reshmi Chicken Kebab", ["malai tikka", "reshmi kebab", "murgh malai tikka"], 220, 22.0, 3.5, 13.2, [p("piece", 30), p("plate", 180)], "Boneless chicken in cream, cheese and curd marinade, grilled", "recipe"),
    ("Mutton Seekh Kebab", ["mutton seekh", "gosht seekh kabab"], 248, 19.0, 4.0, 17.4, [p("piece", 50), p("plate", 200)], "Minced mutton with spices on a skewer, grilled", "recipe"),
    ("Kulcha (Plain)", ["plain kulcha"], 290, 8.4, 50.0, 6.2, [p("piece", 90)], "Leavened maida flatbread cooked on tawa or tandoor", "recipe"),
    ("Kashmiri Pulao", ["kashmiri pulav", "meetha pulao"], 192, 3.2, 31.0, 6.2, RICE_BOWL, "Basmati rice with ghee, saffron, fruit and dry fruits", "recipe"),
    ("Puttu", ["puttu kadala"], 168, 3.4, 33.0, 2.4, [p("piece", 100), p("plate", 200)], "Steamed rice flour and coconut cylinder", "recipe"),
    ("Idiyappam", ["string hoppers", "nool puttu"], 158, 2.8, 34.0, 1.0, [p("piece", 30), p("plate", 150)], "Steamed rice-flour noodle nests", "recipe"),
    ("Sambar Vada", ["sambar vadai", "vada sambar"], 148, 5.4, 17.0, 6.6, [p("vada + sambar", 150)], "1 medu vada soaked in a katori of sambar", "recipe"),
    ("Masala Vada (Dal Vada)", ["paruppu vadai", "dal vada", "chana dal vada"], 318, 12.0, 30.0, 16.8, [p("vada", 40)], "Coarse chana dal patties with onion and spices, deep fried", "recipe"),
    ("Cabbage Thoran / Poriyal", ["muttaikose thoran", "patta gobi poriyal"], 92, 2.0, 8.0, 5.8, DRY_SABZI, "Cabbage stir-fried with coconut, mustard seeds and 1 tsp oil", "recipe"),
    ("Kootu (Dal and Veg)", ["kootu"], 104, 4.6, 12.0, 4.2, KATORI, "Vegetables cooked with moong dal and coconut", "recipe"),
    ("Aloo Puri (Plate)", ["aloo poori", "puri bhaji", "poori aloo"], 187, 3.9, 25.2, 7.9, [p("plate (3 puris)", 240)], "A katori (150 g) of aloo tamatar sabzi with 3 fried puris (90 g)", "recipe"),
    ("Dahi Bhalla / Dahi Vada", ["dahi bhalle", "dahi vada", "thayir vadai"], 168, 5.6, 20.0, 7.4, [p("vada + curd", 80), p("plate (2)", 160)], "Fried urad dal vadas soaked in sweetened curd with chutneys", "recipe"),
    ("Paneer Tikka Masala", ["paneer tikka gravy"], 210, 9.6, 8.0, 15.6, GRAVY, "Grilled paneer in spiced onion-tomato-cream gravy", "recipe"),
    ("Undhiyu", ["oondhiyu"], 168, 4.2, 16.0, 9.8, KATORI, "Gujarati mixed winter vegetables and methi muthiya slow-cooked in oil", "recipe"),
    ("Handvo", ["handva"], 210, 7.0, 26.0, 8.6, [p("piece", 80)], "Baked rice-lentil batter cake with lauki and sesame", "recipe"),
    ("Fafda", ["fafda gathiya"], 520, 14.0, 48.0, 30.0, [p("handful", 30)], "Besan strips, deep fried", "recipe"),
    ("Dal Dhokli", ["dal dhokri"], 132, 5.2, 19.0, 3.8, [p("bowl", 250), p("katori", 150)], "Wheat dumplings simmered in sweet-sour toor dal", "recipe"),
    ("Aloo Posto", ["alu posto", "posto aloo"], 168, 3.2, 16.0, 10.2, DRY_SABZI, "Potatoes cooked in poppy seed paste with mustard oil", "recipe"),
    ("Mishti Doi", ["mishti dahi", "sweet curd bengali"], 158, 4.2, 24.0, 4.8, [p("katori", 100)], "Sweetened, caramelised set curd", "recipe"),
    ("Thukpa", ["thukpa noodle soup"], 78, 4.0, 11.0, 2.0, [p("bowl", 300)], "Noodle soup with vegetables in clear broth", "recipe"),
    ("Aloo Chaat", ["alu chaat"], 168, 2.6, 24.0, 7.0, [p("plate", 150)], "Fried potato cubes tossed with chutneys and chaat masala", "recipe"),
    ("Sweet Corn Chaat / Corn Cup", ["corn cup", "masala corn"], 118, 3.4, 20.0, 3.2, [p("cup", 150)], "Boiled sweet corn with butter, lemon and masala", "recipe"),
    ("Peanut Chikki", ["chikki", "gud chikki"], 500, 13.0, 55.0, 26.0, [p("piece", 25)], "Roasted peanuts set in jaggery", "recipe"),
    ("Popcorn (Salted)", ["popcorn"], 420, 11.0, 66.0, 13.0, [p("bowl", 30), p("small pack", 50)], "Popcorn popped with a little oil and salt", "recipe"),
    ("Phirni", ["firni"], 152, 4.0, 22.0, 5.4, [p("katori", 100)], "Ground rice set in sweetened milk with cardamom", "recipe"),
    ("Seviyan Kheer", ["sewai kheer", "semiya payasam"], 168, 4.4, 25.0, 5.6, [p("katori", 150)], "Roasted vermicelli in sweetened milk", "recipe"),
    ("Coconut Ladoo", ["nariyal ladoo"], 420, 4.0, 52.0, 22.0, [p("ladoo", 25)], "Desiccated coconut with condensed milk or sugar", "recipe"),
    ("Malpua", ["malpua rabdi"], 362, 5.0, 50.0, 16.0, [p("piece", 50)], "Fried sweet batter pancake soaked in syrup", "recipe"),
    ("Soan Papdi", ["son papdi", "patisa"], 510, 6.0, 62.0, 26.0, [p("piece", 25)], "Flaky besan-ghee-sugar sweet", "recipe"),
    ("Rose Sharbat (Rooh Afza)", ["rooh afza", "gulab sharbat"], 48, 0.0, 12.0, 0.0, [p("glass", 250)], "Rose syrup in water", "recipe"),
    ("Aam Panna", ["kairi panha", "raw mango drink"], 52, 0.2, 13.0, 0.0, [p("glass", 250)], "Raw mango pulp drink with sugar and spices", "recipe"),
    ("Thandai", ["thandai milk"], 128, 4.0, 15.0, 5.8, [p("glass", 200)], "Milk with almonds, seeds, spices and sugar", "recipe"),
    ("Mango Lassi", ["aam lassi"], 104, 3.0, 17.0, 2.6, [p("glass", 250)], "Curd blended with ripe mango and a little sugar", "recipe"),
]


_MACROS = ("kcal_per_100g", "protein_g_per_100g", "carbs_g_per_100g", "fat_g_per_100g")


def main() -> None:
    all_rows = RAW_STAPLES + COOKED_DISHES + PACKAGED_STAPLES
    print(
        f"Counts -> raw: {len(RAW_STAPLES)}, cooked: {len(COOKED_DISHES)}, "
        f"packaged: {len(PACKAGED_STAPLES)}, total: {len(all_rows)}"
    )
    assert len(RAW_STAPLES) >= 100, f"Expected >=100 raw, got {len(RAW_STAPLES)}"
    assert len(COOKED_DISHES) >= 150, f"Expected >=150 cooked, got {len(COOKED_DISHES)}"
    assert len(PACKAGED_STAPLES) >= 50, f"Expected >=50 packaged, got {len(PACKAGED_STAPLES)}"
    assert len(all_rows) >= 300, f"Expected >=300 total, got {len(all_rows)}"

    seen_names: set[str] = set()
    catalogue: list[dict[str, object]] = []
    for idx, row in enumerate(all_rows, start=1):
        name, aliases, kcal, pro, carb, fat, portions, assumption, source = row
        assert name not in seen_names, f"Duplicate food name: {name}"
        seen_names.add(name)
        assert 1 <= len(name) <= 200
        assert len(aliases) <= 20
        assert 0 <= kcal <= 900, f"kcal out of range for {name}: {kcal}"
        assert 0 <= pro <= 100 and 0 <= carb <= 100 and 0 <= fat <= 100
        assert round(pro + carb + fat, 1) <= 100.0, (
            f"Macros > 100g for {name}: {pro + carb + fat}"
        )
        assert 0 <= len(assumption) <= 300
        assert source in ("usda_fdc", "recipe", "label")

        food_id = f"019a9000-0000-7000-8000-{idx:012x}"
        catalogue.append(
            {
                "id": food_id,
                "name": name,
                "aliases": aliases,
                "kcal_per_100g": round(float(kcal), 1),
                "protein_g_per_100g": round(float(pro), 1),
                "carbs_g_per_100g": round(float(carb), 1),
                "fat_g_per_100g": round(float(fat), 1),
                "portions": portions,
                "assumption": assumption,
                "source": source,
                "seq": idx,
            }
        )

    for offset, row in enumerate(ADDED_FOODS):
        name, aliases, kcal, pro, carb, fat, portions, assumption, source = row
        assert name not in seen_names, f"Duplicate food name: {name}"
        seen_names.add(name)
        assert len(aliases) <= 20 and 0 <= kcal <= 900
        assert round(pro + carb + fat, 1) <= 100.0, f"Macros > 100g for {name}"
        assert source in ("usda_fdc", "recipe", "label")
        # The energy should come from the macros, within a fifth.
        energy = 4 * pro + 4 * carb + 9 * fat
        assert abs(energy - kcal) <= max(8, kcal * 0.2), f"Energy off for {name}"
        catalogue.append(
            {
                "id": f"019a9000-0000-7000-8000-{ADDED_FIRST_ID + offset:012x}",
                "name": name,
                "aliases": aliases,
                "kcal_per_100g": round(float(kcal), 1),
                "protein_g_per_100g": round(float(pro), 1),
                "carbs_g_per_100g": round(float(carb), 1),
                "fat_g_per_100g": round(float(fat), 1),
                "portions": portions,
                "assumption": assumption,
                "source": source,
                "seq": ADDED_FIRST_SEQ + offset,
            }
        )

    # The dishes written as recipes, some of them made of foods above.
    known = {
        number: tuple(row[key] for key in _MACROS)
        for number, row in enumerate(catalogue, start=1)
    }
    assert len(catalogue) == MORE_DISHES_FIRST_ID - 1
    for offset, row in enumerate(dish_recipes.rows(known)):  # type: ignore[arg-type]
        name, aliases, kcal, pro, carb, fat, portions, assumption, source = row
        assert name not in seen_names, f"Duplicate food name: {name}"
        seen_names.add(name)
        catalogue.append(
            {
                "id": f"019a9000-0000-7000-8000-{MORE_DISHES_FIRST_ID + offset:012x}",
                "name": name,
                "aliases": aliases,
                "kcal_per_100g": round(float(kcal), 1),
                "protein_g_per_100g": round(float(pro), 1),
                "carbs_g_per_100g": round(float(carb), 1),
                "fat_g_per_100g": round(float(fat), 1),
                "portions": portions,
                "assumption": assumption,
                "source": source,
                "seq": MORE_DISHES_FIRST_SEQ + offset,
            }
        )

    # The fixes come last: some are to added foods. Each food is found by
    # the number at the end of its id, which is also its place in the list.
    seqs = [int(fix["seq"]) for fix in LATER_FIXES]
    assert seqs == sorted(seqs) and len(set(seqs)) == len(seqs), "seqs out of order"
    for fix in LATER_FIXES:
        number = int(fix.get("food", fix.get("seed_seq", 0)))
        row = catalogue[number - 1]
        assert str(row["id"]).endswith(f"{number:012x}"), f"No food {number}"
        row.update({k: v for k, v in fix.items() if k not in ("seed_seq", "food", "add", "drop")})
        drop, add = fix.get("drop", []), fix.get("add", [])
        assert set(drop) <= set(row["aliases"]), f"Nothing to take off {row['name']}"
        assert not set(add) & set(row["aliases"]), f"Already on {row['name']}"
        row["aliases"] = [a for a in row["aliases"] if a not in drop] + list(add)
        assert len(row["aliases"]) <= 20, f"Too many names for {row['name']}"

    # A new dish's names, and the ones added now, are on no other food.
    owners: dict[str, set[str]] = {}
    for row in catalogue:
        for name in {row["name"].lower(), *(a.lower() for a in row["aliases"])}:
            owners.setdefault(name, set()).add(row["name"])
    for row in catalogue[MORE_DISHES_FIRST_ID - 1 :]:
        for name in {row["name"].lower(), *(a.lower() for a in row["aliases"])}:
            assert len(owners[name]) == 1, f"{name!r} is on {owners[name]}"
    for fix in MORE_DISHES_FIXES:
        for name in fix.get("add", []):  # type: ignore[attr-defined]
            assert len(owners[name]) == 1, f"{name!r} is on {owners[name]}"

    JSON_OUT.parent.mkdir(parents=True, exist_ok=True)
    JSON_OUT.write_text(
        json.dumps(catalogue, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(f"Wrote {JSON_OUT.stat().st_size} bytes to {JSON_OUT}")


if __name__ == "__main__":
    main()
