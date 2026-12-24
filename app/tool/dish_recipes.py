"""The dishes added on 24 Dec 2026, each written as its recipe.

A dish's calories are never typed in by hand. Each row lists what goes in, in
grams, and what the cooked dish weighs, and the numbers are worked out from
dish_ingredients.py. "#264 100" means 100 g of a food already in the
catalogue, for plates made of finished dishes. Oil in a fried dish is only
what soaks in.

Once its migration is applied this list stays as it is, since the server has
these rows under these numbers. A later change to a dish goes in LATER_FIXES,
and more dishes in a list of their own, each with a new migration.

    python app/tool/dish_recipes.py          prints every dish to check
    python app/tool/build_food_catalogue.py  puts them in foods.json
"""

from __future__ import annotations

import re
from typing import NamedTuple

from dish_ingredients import FROM_CATALOGUE, OTHERS


class Dish(NamedTuple):
    group: str
    name: str
    aliases: list[str]
    recipe: str
    cooked: float
    portions: list[tuple[str, float]]
    how: str


class Raw(NamedTuple):
    """A food eaten as it is, with USDA FoodData Central's own numbers."""

    group: str
    name: str
    aliases: list[str]
    per_100g: tuple[float, float, float, float]
    portions: list[tuple[str, float]]
    how: str


DRY = [("katori", 120), ("small katori", 80), ("plate", 180)]
GRAVY = [("katori", 150), ("bowl", 250)]
RICE = [("katori", 150), ("plate", 250), ("bowl", 200)]
SOUP = [("bowl", 200), ("cup", 150)]
SWEET = [("katori", 150), ("small katori", 100)]
# Had by the mini bowl, like the halwas that were here before.
HALWA = [("small katori", 80), ("katori", 120)]
GLASS = [("glass", 250), ("cup", 150)]
SMALL_GLASS = [("glass", 200), ("cup", 150)]

# Dishes someone cooks and can say how much oil went in. Bought sweets,
# bakery puffs and chaat have fat too, but nobody at the table chose it.
COOKED_IN_OIL = {
    "Sabzi", "Paneer", "Dal and beans", "Breads", "Rice", "Breakfast and South Indian",
    "Chicken", "Mutton and other meat", "Fish and seafood", "Soups", "Indo-Chinese",
}


def sizes(noun: str, medium: float, small: float, large: float) -> list[tuple[str, float]]:
    return [(f"medium {noun}", medium), (f"small {noun}", small), (f"large {noun}", large)]


ALL: list[Dish | Raw] = []
_group = ""


def group(name: str) -> None:
    global _group
    _group = name


def dish(name: str, aliases: str, recipe: str, cooked: float, portions: list[tuple[str, float]], how: str) -> None:
    ALL.append(Dish(_group, name, _names(aliases), recipe, cooked, portions, how))


def raw(name: str, aliases: str, per_100g: tuple[float, float, float, float], portions: list[tuple[str, float]], how: str) -> None:
    ALL.append(Raw(_group, name, _names(aliases), per_100g, portions, how))


def _names(aliases: str) -> list[str]:
    return [a.strip() for a in aliases.split(";") if a.strip()]


# --------------------------------------------------------------------------
group("Sabzi")
dish("Sukhi Aloo ki Sabzi (Dry Potato)", "aloo sabzi; aloo ki sukhi sabzi; sukhe aloo; sukha aloo; aloo fry; batata bhaji; aloo bhaja; bombay potato; potato fry; urulai roast; aloo bhujia sabzi", "potato 130, oil 9, masala 3", 120, DRY, "Diced potatoes fried with spices in 2 tsp oil per katori")
dish("Aloo Gobhi Matar", "aloo gobi matar; gobhi aloo matar; aloo matar gobhi; potato cauliflower peas", "potato 50, cauliflower 75, peas 25, tomato 15, oil 6.8, masala 2", 120, DRY, "Potato, cauliflower and peas cooked dry with 1.5 tsp oil per katori")
dish("Aloo Beans ki Sabzi", "aloo beans; beans aloo; aloo french beans; aloo fali; aloo phaliyan; beans ki sabzi", "potato 70, beans 60, tomato 15, oil 6.8, masala 2", 120, DRY, "Potato and French beans with spices and 1.5 tsp oil per katori")
dish("Aloo Gajar Matar", "aloo gajar; gajar aloo; aloo gajar ki sabzi; carrot potato peas", "potato 60, carrot 45, peas 35, tomato 10, oil 6.8, masala 2", 120, DRY, "Potato, carrot and peas with 1.5 tsp oil per katori")
dish("Aloo Patta Gobhi (Cabbage Potato)", "aloo cabbage; cabbage potato; aloo bandh gobhi; kobi batata; patta gobhi aloo; aloo patta gobi", "potato 50, cabbage 95, tomato 10, oil 6.8, masala 2", 120, DRY, "Cabbage and potato cooked dry with 1.5 tsp oil per katori")
dish("Aloo Bhindi", "aloo bhindi ki sabzi; bhindi aloo; potato okra", "potato 65, okra 75, onion 15, oil 9, masala 2", 120, DRY, "Okra and potato fried with 2 tsp oil per katori")
dish("Aloo Pyaz ki Sabzi", "aloo pyaz; pyaz aloo; pyaz ki sabzi; aloo pyaaz; onion potato", "potato 100, onion 55, oil 6.8, masala 2", 120, DRY, "Potato and onion with 1.5 tsp oil per katori")
dish("Aloo Parwal ki Sabzi (Pointed Gourd)", "aloo parwal; parwal aloo; aloo potol; potoler dalna; bharwa parwal; potol; parval aloo", "potato 55, pointed gourd 75, onion 20, tomato 15, oil 6.8, masala 3", 120, DRY, "Pointed gourd and potato with 1.5 tsp oil per katori")
dish("Aloo Karela", "aloo karela ki sabzi; karela aloo; karela batata", "potato 60, karela 85, onion 20, oil 9, masala 2", 120, DRY, "Bitter gourd and potato fried with 2 tsp oil per katori")
dish("Soya Aloo ki Sabzi", "soya aloo; aloo soya; aloo soyabean; aloo nutri; nutri aloo; nutrela aloo; soya chunks aloo", "potato 55, soya chunks 15, onion 20, tomato 30, oil 6.8, masala 3", 150, GRAVY, "Soya chunks and potato in onion-tomato gravy with 1.5 tsp oil per katori")
dish("Dahi Wale Aloo (Potato in Curd)", "dahi aloo; dahi wale aloo; aloo dahi; dahi ke aloo; mathura ke aloo", "potato 80, curd 60, besan 2, oil 4.5, masala 2", 150, GRAVY, "Potatoes in a thin curd gravy with 1 tsp oil per katori")
dish("Lasaniya Batata (Garlic Potato)", "lasaniya batata; lahsuni aloo; lasuni aloo; garlic potato; lahsun aloo", "potato 115, garlic 7, tomato 15, oil 9, masala 3", 120, DRY, "Potatoes in red garlic paste with 2 tsp oil per katori")
dish("Dosa Aloo Masala", "aloo masala; dosa masala; dosa ka aloo; poori masala; potato palya; potato masala; urulai masala", "potato 95, onion 35, chana dal 2, oil 4.5", 120, DRY, "Mashed potato and onion with mustard seeds and 1 tsp oil per katori")
dish("Kurkuri Bhindi (Crispy Okra)", "kurkuri bhindi; crispy bhindi; bhindi kurkuri; fried okra; karari bhindi", "okra 130, besan 15, rice flour 5, oil 14, masala 2", 90, [("katori", 60), ("plate", 120)], "Thin okra in a gram flour coat, deep fried, about 2 tsp oil soaked in per katori")
dish("Bharwa Bhindi (Stuffed Okra)", "bharwa bhindi; bharva bhindi; stuffed bhindi; masala stuffed okra; bhindi sambhariya; bharli bhendi", "okra 130, besan 8, peanuts 4, masala 5, oil 9", 120, DRY, "Okra filled with spiced gram flour, cooked in 2 tsp oil per katori")
dish("Dahi Bhindi (Okra in Curd)", "dahi bhindi; dahi wali bhindi; bhindi raita; vendakkai pachadi; bhindi kadhi", "okra 75, curd 65, onion 15, besan 2, oil 6.8, masala 2", 150, GRAVY, "Fried okra in a curd gravy with 1.5 tsp oil per katori")
dish("Bharwa Karela (Stuffed Bitter Gourd)", "bharwa karela; bharva karela; stuffed karela; bharela karela; masala karela; kalonji karela", "karela 110, onion 45, besan 5, masala 5, oil 9", 120, [("piece", 45), ("katori", 120)], "Bitter gourd filled with onion and spices, cooked in 2 tsp oil per katori")
dish("Achari Baingan", "achari baigan; achaari baingan; khatte baingan; dahi baingan; pickle brinjal", "brinjal 140, onion 20, tomato 25, curd 10, oil 9, masala 3", 120, DRY, "Brinjal cooked with pickle spices, a little curd and 2 tsp oil per katori")
dish("Baingan Bhaja (Fried Brinjal)", "baingan bhaja; begun bhaja; baingan fry; brinjal fry; baigan fry; fried brinjal; vangyache kaap", "brinjal 100, rice flour 5, oil 12, masala 1", 80, [("slice", 40), ("plate", 120)], "Thick brinjal slices fried in mustard oil, about 1.5 tsp oil soaked in per slice")
dish("Baingan Chokha (Roasted, Little Oil)", "baingan chokha; baigan chokha; tamatar chokha; tomato chokha; chokha; begun pora", "brinjal 190, tomato 35, onion 12, garlic 2, oil 2.3", 150, GRAVY, "Fire-roasted brinjal mashed with tomato, garlic and 0.5 tsp raw mustard oil per katori")
dish("Suran ki Sabzi (Yam)", "suran; jimikand; jimmikand; zimikand; yam sabzi; elephant yam; senai; ol", "yam 110, onion 20, tomato 25, oil 6.8, masala 3", 120, DRY, "Yam cooked with onion, tomato and 1.5 tsp oil per katori")
dish("Kundru ki Sabzi (Ivy Gourd / Tindora)", "kundru; tindora; tendli; tindli; tondli; kovakkai; dondakaya; tondekai; ivy gourd; tendli bhaji", "ivy gourd 150, onion 20, oil 6.8, masala 3", 120, DRY, "Ivy gourd fried with onion and 1.5 tsp oil per katori")
dish("Gawar Phali ki Sabzi (Cluster Beans)", "gawar; gawar phali; guar; gavar; gwar phali; guar phali; gavar bhaji; cluster beans; kothavarangai; goru chikkudu", "cluster beans 120, potato 20, tomato 15, oil 6.8, masala 3", 120, DRY, "Cluster beans with a little potato and 1.5 tsp oil per katori")
dish("Sem ki Sabzi (Flat Beans)", "sem; sem phali; sem ki phali; papdi ki sabzi; valor papdi; surti papdi; avarakkai; chikkudukaya; flat beans", "flat beans 110, potato 30, tomato 15, oil 6.8, masala 3", 120, DRY, "Flat green beans with a little potato and 1.5 tsp oil per katori")
dish("Shalgam ki Sabzi (Turnip)", "shalgam; shaljam; shalgum; turnip; turnip sabzi; gonglu", "turnip 140, onion 25, tomato 25, oil 6.8, masala 3", 120, DRY, "Turnip with onion, tomato and 1.5 tsp oil per katori")
dish("Mooli ki Sabzi (Radish with Leaves)", "mooli sabzi; mooli bhujia; mooli bhaji; mooli saag; mooli ka saag; radish sabzi; mullangi poriyal", "radish 120, mustard leaves 45, oil 6.8, masala 2", 120, DRY, "Radish and its leaves with 1.5 tsp oil per katori")
dish("Chukandar ki Sabzi (Beetroot Poriyal)", "chukandar sabzi; beetroot sabzi; beetroot poriyal; beetroot thoran; beetroot palya", "beetroot 130, coconut 8, oil 4.5, masala 1", 120, DRY, "Beetroot with fresh coconut and 1 tsp oil per katori")
dish("Gajar Beans Poriyal (Carrot Beans)", "carrot beans poriyal; carrot poriyal; gajar beans; beans carrot; carrot beans; carrot palya", "carrot 75, beans 60, coconut 8, oil 4.5", 120, DRY, "Carrot and beans with fresh coconut and 1 tsp oil per katori")
dish("Palak ki Sabzi (Plain Spinach)", "palak; palak sabzi; palak bhaji; palak saag; sauteed spinach; keerai masiyal; palakura", "spinach 200, onion 25, garlic 4, oil 6.8", 120, DRY, "Chopped spinach cooked down with garlic and 1.5 tsp oil per katori")
dish("Methi ki Sabzi (Fenugreek Leaves)", "methi sabzi; methi bhaji; methi saag; methi ki bhaji; menthikura", "methi 140, onion 30, garlic 3, oil 6.8", 120, DRY, "Fresh fenugreek leaves with onion and 1.5 tsp oil per katori")
dish("Chaulai ka Saag (Amaranth Leaves)", "chaulai; cholai; chaulai saag; lal saag; laal saag; lal bhaji; keerai; keerai poriyal; thotakura; amaranth leaves", "amaranth 190, onion 20, garlic 4, oil 6.8", 120, DRY, "Amaranth leaves with garlic and 1.5 tsp oil per katori")
dish("Bathua ka Saag", "bathua; bathua saag; bathuwa; bathua ki sabzi; bathua bhaji", "bathua 180, makki 6, garlic 4, ghee 6.8", 150, GRAVY, "Bathua leaves mashed with a little maize flour and 1.5 tsp ghee per katori")
dish("Chana Saag (Gram Leaves)", "chane ka saag; chana ka saag; chana bhaji; chane ki bhaji; gram leaves", "gram leaves 100, makki 5, garlic 3, ghee 4.5", 150, GRAVY, "Tender gram plant leaves mashed with maize flour and 1 tsp ghee per katori")
dish("Suva ki Sabzi (Dill with Moong Dal)", "suva; sowa; shepu; shepu bhaji; suva bhaji; sabbasige; dill leaves; dill", "dill 110, moong 14, garlic 4, oil 6.8", 120, DRY, "Dill leaves with moong dal and 1.5 tsp oil per katori")
dish("Kamal Kakdi ki Sabzi (Lotus Stem)", "kamal kakdi; lotus stem; lotus root; nadru; nadru yakhni; bhee; bhein; kamal kakri", "lotus stem 100, onion 25, tomato 35, oil 6.8, masala 3", 150, GRAVY, "Lotus stem in onion-tomato gravy with 1.5 tsp oil per katori")
dish("Sahjan ki Sabzi (Drumstick Curry)", "sahjan ki phali; drumstick curry; drumstick sabzi; saragva; murungakkai curry; munagakaya; sheng bhaji", "drumstick 80, potato 35, tomato 30, besan 4, oil 6.8, masala 3", 150, GRAVY, "Drumstick and potato curry with 1.5 tsp oil per katori")
dish("Arbi Curry (Colocasia in Gravy)", "arbi curry; arbi gravy; arbi rasedar; dahi arbi; arbi ki sabzi rasedar; chamadumpa", "taro 75, tomato 35, curd 15, oil 6.8, masala 3", 150, GRAVY, "Colocasia in a tomato and curd gravy with 1.5 tsp oil per katori")
dish("Kantola ki Sabzi (Spiny Gourd)", "kantola; kakoda; kakora; kartoli; kakrol; spiny gourd; kankoda", "spiny gourd 140, onion 15, oil 6.8, masala 3", 120, DRY, "Spiny gourd fried with onion and 1.5 tsp oil per katori")
dish("Chichinda ki Sabzi (Snake Gourd)", "chichinda; snake gourd; padwal; pudalangai; potlakaya; chachinda", "snake gourd 160, moong 5, coconut 6, oil 4.5", 120, DRY, "Snake gourd with a little moong dal, coconut and 1 tsp oil per katori")
dish("Kacche Papite ki Sabzi (Raw Papaya)", "papite ki sabzi; kaccha papita; raw papaya sabzi; papaya sabzi; sambharo; papaya sambharo", "raw papaya 150, chana dal 3, oil 4.5, masala 2", 120, DRY, "Raw papaya with spices and 1 tsp oil per katori")
dish("Kache Kele ke Kofte (Raw Banana Kofta)", "kele ke kofte; kela kofta; kele ka kofta; raw banana kofta; kacche kele ke kofte", "plantain 60, besan 8, onion 25, tomato 35, oil 13.5, masala 3", 150, GRAVY, "Fried raw banana balls in onion-tomato gravy, 3 tsp oil per katori")
dish("Matar ki Sabzi (Green Peas)", "matar sabzi; sukhe matar; matar ki ghugni; hare matar; peas sabzi; green peas sabzi; vatana bhaji", "peas 110, onion 20, tomato 15, oil 6.8, masala 2", 120, DRY, "Green peas with onion, tomato and 1.5 tsp oil per katori")
dish("Matar ka Nimona (Ground Peas Curry)", "nimona; matar nimona; hare matar ka nimona; peas curry", "peas 75, potato 25, onion 10, tomato 10, oil 6.8, masala 3", 150, GRAVY, "Coarsely ground green peas with potato and 1.5 tsp oil per katori")
dish("Shimla Mirch Besan (Capsicum with Gram Flour)", "shimla mirch besan; besan shimla mirch; shimla mirch ki sabzi; capsicum sabzi; capsicum besan; capsicum zunka", "capsicum 120, besan 14, oil 9, masala 2", 120, DRY, "Capsicum with roasted gram flour and 2 tsp oil per katori")
dish("Bharwa Shimla Mirch (Stuffed Capsicum)", "bharwa shimla mirch; bharva shimla mirch; stuffed capsicum; stuffed bell pepper; stuffed shimla mirch", "capsicum 100, potato 65, paneer 12, onion 10, oil 6.8, masala 2", 150, [("capsicum", 150)], "One capsicum filled with potato and a little paneer, 1.5 tsp oil")
dish("Corn Capsicum Masala", "corn masala; corn capsicum; makai ki sabzi; corn curry; corn sabzi; baby corn masala", "corn 70, capsicum 40, onion 25, tomato 40, cream 6, oil 6.8, masala 2", 150, GRAVY, "Sweet corn and capsicum in onion-tomato gravy with 1.5 tsp oil per katori")
dish("Sev Tamatar ki Sabzi", "sev tamatar; sev tameta; sev tameta nu shaak; sev bhaji; sev ki sabzi; shev bhaji; sev tomato", "tomato 110, onion 25, sev 20, oil 6.8, sugar 2, masala 2", 150, GRAVY, "Tomato gravy with gram flour sev on top, 1.5 tsp oil per katori")
dish("Papad ki Sabzi", "papad sabzi; papad curry; papad ki sabji; methi papad", "papad 15, curd 55, tomato 20, besan 3, oil 6.8, masala 2", 150, GRAVY, "Roasted papad in a curd gravy with 1.5 tsp oil per katori")
dish("Mangodi ki Sabzi (Moong Dal Drops)", "mangodi; mangodi aloo; moong wadi; moong vadi; badi ki sabzi; bari ki sabzi; mungodi", "moong wadi 22, potato 35, tomato 30, oil 6.8, masala 3", 150, GRAVY, "Sun-dried moong dal drops with potato and 1.5 tsp oil per katori")
dish("Aloo Wadi (Punjabi Urad Dumplings)", "aloo wadi; aloo vadi; aloo wadiyan; wadiyan; amritsari wadi; urad wadi; aloo badi", "urad wadi 16, potato 70, onion 15, tomato 30, oil 6.8, masala 3", 150, GRAVY, "Dried urad dal dumplings with potato and 1.5 tsp oil per katori")
dish("Ker Sangri", "ker sangri ki sabzi; sangri; sangri ki sabzi; panchkuta; panchkutta", "dried sangri 32, raisins 3, curd 12, oil 11.3, masala 3", 120, DRY, "Dried desert beans and berries cooked in 2.5 tsp oil per katori")
dish("Veg Kolhapuri", "vegetable kolhapuri; mix veg kolhapuri; kolhapuri sabzi", "potato 25, carrot 20, beans 20, cauliflower 25, peas 12, onion 25, tomato 35, dry coconut 4, cashew 3, oil 9, masala 4", 150, GRAVY, "Mixed vegetables in a spicy coconut gravy with 2 tsp oil per katori")
dish("Veg Handi (Creamy Mixed Veg)", "veg handi; veg jaipuri; veg makhanwala; diwani handi; subz handi; veg makhani; mix veg gravy", "potato 25, carrot 20, beans 20, cauliflower 20, peas 12, onion 20, tomato 35, cream 12, cashew 5, oil 6.8, masala 3", 150, GRAVY, "Mixed vegetables in a cream and cashew gravy with 1.5 tsp oil per katori")
dish("Veg Jalfrezi", "vegetable jalfrezi; veg kadai; kadai veg; kadhai veg; kadai vegetable", "capsicum 35, carrot 25, beans 25, cauliflower 25, onion 25, tomato 35, oil 6.8, masala 3", 150, GRAVY, "Capsicum, carrot, beans and cauliflower in tomato masala with 1.5 tsp oil per katori")
dish("Veg Kurma (South Indian)", "veg kurma; vegetable kurma; vegetable korma; kurma; saagu; sagu", "potato 30, carrot 25, beans 20, peas 15, onion 15, coconut 14, cashew 3, oil 4.5, masala 2", 150, GRAVY, "Mixed vegetables in ground coconut gravy with 1 tsp oil per katori")
dish("Sauteed Vegetables (Light Oil)", "sauteed vegetables; sauteed veggies; stir fried vegetables; stir fry vegetables; grilled vegetables; exotic vegetables; broccoli stir fry", "broccoli 40, carrot 30, beans 30, capsicum 30, mushroom 20, oil 4.5", 120, DRY, "Broccoli, carrot, beans, capsicum and mushroom tossed in 1 tsp oil per katori")
dish("Palak Chole (Chickpeas with Spinach)", "palak chole; chole palak; chana palak; palak chana; saag chana", "chickpeas 28, spinach 70, onion 20, tomato 25, oil 6.8, masala 3", 150, GRAVY, "Chickpeas in spinach gravy with 1.5 tsp oil per katori")
dish("Palak Tofu", "tofu palak; matar tofu; tofu curry; tofu sabzi", "spinach 110, tofu 60, onion 20, tomato 20, oil 6.8, masala 2", 150, GRAVY, "60 g tofu in spinach gravy with 1.5 tsp oil per katori")
dish("Soya Chaap Masala (Gravy)", "soya chaap; chaap; chaap masala; soya chaap curry; soya chaap gravy; kadai chaap; chaap gravy", "soya chaap 60, onion 25, tomato 35, curd 10, cream 8, oil 9, masala 3", 150, GRAVY, "60 g soya chaap in onion-tomato gravy with a little cream and 2 tsp oil per katori")
dish("Soya Chaap Tikka (Tandoori / Malai)", "soya chaap tikka; malai chaap; tandoori chaap; afghani chaap; chaap tikka; malai soya chaap", "soya chaap 70, curd 20, cream 10, butter 4.6, masala 2", 105, [("piece", 35), ("plate (6)", 210)], "Soya chaap in curd and cream, cooked in a tandoor, about 2 tsp butter per plate")
dish("Sai Bhaji (Sindhi Spinach and Dal)", "sai bhaji; sindhi sai bhaji; sindhi saag", "spinach 85, chana dal 16, potato 15, brinjal 10, tomato 20, oil 4.5", 150, GRAVY, "Spinach, chana dal and vegetables mashed together with 1 tsp oil per katori")
dish("Shukto (Bengali Mixed Veg)", "shukto; sukto; shuktoni", "potato 25, plantain 20, brinjal 20, karela 10, sweet potato 15, drumstick 10, urad wadi 4, milk 20, oil 6.8", 150, GRAVY, "Bitter gourd, potato, raw banana and brinjal with a little milk and 1.5 tsp oil per katori")
dish("Labra (Bengali Mixed Veg)", "labra; chorchori; charchari; chochchori; santula", "pumpkin 45, potato 35, brinjal 25, cabbage 25, radish 15, oil 6.8, masala 2", 120, DRY, "Pumpkin, potato, brinjal and cabbage with 1.5 tsp mustard oil per katori")
dish("Mochar Ghonto (Banana Flower)", "mochar ghonto; mocha ghonto; banana flower; vazhaipoo; vazhaipoo poriyal; kele ke phool", "banana flower 110, potato 25, coconut 6, oil 6.8, sugar 1, masala 2", 120, DRY, "Banana flower with potato, coconut and 1.5 tsp oil per katori")
dish("Dhokar Dalna (Lentil Cake Curry)", "dhokar dalna; dhoka dalna; dhokar", "chana dal 28, potato 25, tomato 25, oil 11.3, masala 3", 150, GRAVY, "Fried lentil cakes and potato in gravy, 2.5 tsp oil per katori")
dish("Alu chi Patal Bhaji (Colocasia Leaves)", "patal bhaji; aluchi bhaji; alu chi bhaji; aluche fatfate; arbi ke patte ki sabzi", "taro leaves 60, chana dal 10, peanuts 5, jaggery 3, tamarind 2, besan 3, oil 4.5", 150, GRAVY, "Colocasia leaves with chana dal, peanuts, jaggery and 1 tsp oil per katori")
dish("Olan (Ash Gourd in Coconut Milk)", "olan; ash gourd curry; kumbalanga curry; safed petha ki sabzi; ash gourd", "ash gourd 100, lobia 8, coconut milk 30, oil 2.3", 150, GRAVY, "Ash gourd and a few beans in coconut milk with 0.5 tsp coconut oil per katori")
dish("Erissery (Pumpkin and Beans)", "erissery; erisseri; mathanga erissery", "pumpkin 90, lobia 12, coconut 14, oil 4.5", 150, GRAVY, "Pumpkin and beans with ground coconut and 1 tsp coconut oil per katori")
dish("Theeyal (Roasted Coconut Curry)", "theeyal; ulli theeyal; ulli curry", "coconut 20, onion 55, tamarind 4, oil 6.8, masala 3", 150, GRAVY, "Small onions in roasted coconut and tamarind gravy with 1.5 tsp oil per katori")
dish("Vatha Kulambu (Tamarind Gravy)", "vatha kulambu; vathal kuzhambu; kara kulambu; kara kuzhambu; puli kulambu; ennai kathirikai kulambu; pulusu; vankaya pulusu; bendakaya pulusu; gojju", "onion 40, brinjal 35, tomato 20, tamarind 8, jaggery 2, oil 9, masala 5", 150, GRAVY, "Brinjal and onion in a thick tamarind gravy with 2 tsp oil per katori")
dish("Veg Stew (Kerala Ishtu)", "veg stew; vegetable stew; ishtu; kerala stew; appam stew", "potato 45, carrot 20, beans 15, onion 15, coconut milk 40, oil 2.3", 150, GRAVY, "Potato, carrot and beans in coconut milk with 0.5 tsp coconut oil per katori")

# --------------------------------------------------------------------------
group("Paneer")
dish("Paneer Do Pyaza", "paneer do pyaaza; paneer do piaza; pyaz paneer", "paneer 60, onion 60, tomato 30, cream 3, oil 6.8, masala 3", 150, GRAVY, "60 g paneer with plenty of onion and 1.5 tsp oil per katori")
dish("Paneer Lababdar", "paneer lababdaar; paneer angara; paneer handi; paneer kolhapuri; paneer patiala", "paneer 60, tomato 45, onion 20, cashew 6, cream 10, butter 4.5, oil 4.5, masala 3", 150, GRAVY, "60 g paneer in a rich tomato, cashew and cream gravy with 1 tsp butter and 1 tsp oil per katori")
dish("Paneer Jalfrezi", "paneer jhalfrezi; paneer capsicum; paneer shimla mirch; shimla mirch paneer", "paneer 55, capsicum 35, onion 25, tomato 35, oil 6.8, masala 3", 150, GRAVY, "55 g paneer with capsicum in tomato masala, 1.5 tsp oil per katori")
dish("Paneer Pasanda", "paneer pasand; stuffed paneer curry; paneer kofta; paneer kofta curry", "paneer 65, cornflour 4, cashew 8, cream 8, onion 20, tomato 30, oil 11.3, masala 2", 150, GRAVY, "Fried, stuffed paneer slices in cashew gravy, 2.5 tsp oil per katori")
dish("Methi Paneer", "paneer methi; methi malai paneer; paneer methi malai", "paneer 55, methi 30, onion 20, cashew 5, cream 10, oil 6.8, masala 2", 150, GRAVY, "55 g paneer with fenugreek leaves in a light cream gravy, 1.5 tsp oil per katori")
dish("Paneer Kali Mirch (White Gravy)", "paneer kali mirch; kali mirch paneer; paneer korma; white gravy paneer; malai paneer; paneer malai", "paneer 60, cashew 10, cream 8, curd 15, onion 25, oil 6.8", 150, GRAVY, "60 g paneer in white cashew and curd gravy with 1.5 tsp oil per katori")
dish("Paneer 65 (Fried)", "paneer 65; fried paneer; crispy paneer; paneer fry; paneer popcorn; paneer nuggets", "paneer 75, cornflour 9, maida 5, curd 6, oil 10.5, masala 2", 100, [("plate", 150), ("piece", 15)], "Paneer cubes in a thin spiced coat, deep fried, about 3.5 tsp oil soaked in per plate")
dish("Paneer Manchurian", "paneer manchurian dry; paneer manchurian gravy", "paneer 60, cornflour 8, maida 5, onion 15, capsicum 12, soy sauce 5, chilli sauce 8, oil 10", 130, [("katori", 150), ("plate", 200)], "Fried paneer in garlic and soy sauce, 2.5 tsp oil per katori")

# --------------------------------------------------------------------------
group("Dal and beans")
dish("Langar Dal (Black Urad and Chana)", "langar dal; langar wali dal; maa chole ki dal; maa chole; urad chana dal; kali dal; kaali dal; amritsari dal", "whole urad 22, chana dal 9, onion 12, ghee 4.5, masala 2", 150, GRAVY, "Whole black urad and chana dal cooked slowly with 1 tsp ghee per katori")
dish("Sukhi Moong Dal (Dry)", "sukhi moong dal; sookhi moong dal; dry moong dal; sukhi dal; moong dal sabzi; sukhi urad dal", "moong 40, onion 10, oil 6.8, masala 2", 120, DRY, "Moong dal cooked dry so each grain stays whole, 1.5 tsp oil per katori")
dish("Gujarati Dal / Amti (Sweet and Sour)", "gujarati dal; amti; aamti; katachi amti; meethi dal; khatti meethi dal", "toor 24, jaggery 5, tamarind 2, peanuts 2, tomato 10, oil 4.5, masala 2", 150, GRAVY, "Thin toor dal with jaggery, tamarind and 1 tsp oil per katori")
dish("Cholar Dal (Bengali Chana Dal)", "cholar dal; chholar dal; bengali chana dal; narkel cholar dal", "chana dal 32, coconut 6, sugar 2, ghee 4.5, masala 1", 150, GRAVY, "Chana dal with coconut pieces, a little sugar and 1 tsp ghee per katori")
dish("Tomato Pappu / Khatti Dal", "tomato pappu; khatti dal; tomato dal; tamatar dal; andhra pappu; pappu; mamidikaya pappu; hyderabadi dal", "toor 26, tomato 45, onion 12, tamarind 1, oil 4.5, masala 1", 150, GRAVY, "Toor dal cooked with tomato and tamarind, 1 tsp oil per katori")
dish("Gongura Pappu (Sorrel Leaf Dal)", "gongura pappu; gongura dal; gongura; ambadi dal; ambadi bhaji", "toor 25, gongura 40, onion 10, oil 4.5, masala 1", 150, GRAVY, "Toor dal with sour sorrel leaves and 1 tsp oil per katori")
dish("Methi Dal (Fenugreek Leaf Dal)", "methi dal; dal methi; methi moong dal; menthikura pappu", "moong 26, methi 30, garlic 2, oil 4.5", 150, GRAVY, "Moong dal with fenugreek leaves and 1 tsp oil per katori")
dish("Matar ki Dal (Split Peas)", "matar ki dal; matar dal; yellow peas dal; split pea dal; vatana dal", "split peas 28, tomato 15, onion 10, oil 4.5, masala 2", 150, GRAVY, "Yellow split peas with onion, tomato and 1 tsp oil per katori")
dish("Ragda (White Peas Curry)", "ragda; safed matar; white peas; white peas curry; matra; vatana usal; sukha matar; safed vatana", "split peas 38, onion 15, tomato 20, oil 4.5, masala 3", 150, GRAVY, "Dried white peas in a thick curry with 1 tsp oil per katori")
dish("Kulthi ki Dal (Horse Gram)", "kulthi; kulthi dal; kulith; kollu; horse gram; ulavalu; ulavacharu; hurali; gahat dal", "horse gram 28, onion 10, tomato 15, oil 4.5, masala 2", 150, GRAVY, "Horse gram with onion, tomato and 1 tsp oil per katori")
dish("Vaal Usal (Field Beans)", "vaal; vaal usal; val usal; dalimbi usal; vaal dal; lilva; avarekalu; field beans", "val 32, onion 15, coconut 5, jaggery 2, oil 4.5, masala 2", 150, GRAVY, "Field beans with coconut, a little jaggery and 1 tsp oil per katori")
dish("Soybean Curry (Whole Beans)", "soyabean ki sabzi; soyabean; soyabean curry; soybean curry; bhatt ki dal; bhatt ki churkani", "soybean 28, onion 20, tomato 30, oil 4.5, masala 3", 150, GRAVY, "Whole soybeans in onion-tomato gravy with 1 tsp oil per katori")
dish("Sindhi Kadhi", "sindhi kadi; sindhi curry", "besan 10, potato 25, okra 10, beans 10, tomato 15, tamarind 2, oil 4.5, masala 2", 150, GRAVY, "Roasted gram flour and tamarind curry with vegetables, 1 tsp oil per katori")
dish("Moru Curry (Kerala Curd Curry)", "moru curry; moru kachiyathu; mor kuzhambu; mor kulambu; pulissery; kalan; majjiga pulusu; majjige huli", "curd 90, coconut 10, ash gourd 30, oil 4.5", 150, GRAVY, "Spiced curd curry with ground coconut and 1 tsp coconut oil per katori")
dish("Sundal (Chickpeas with Coconut)", "sundal; chana sundal; kondakadalai sundal; channa sundal; peanut sundal", "chickpeas 42, coconut 6, oil 3.4", 120, DRY, "Chickpeas tossed dry with fresh coconut and 0.75 tsp oil per katori")
dish("Dal Baati Churma (Plate)", "dal baati churma; dal bati churma; dal bati; dal baati plate", "#178 150, #413 120, atta 20, ghee 12, jaggery 14", 316, [("plate", 315)], "Two baatis with ghee, a katori of mixed dal and a small helping of sweet churma")
dish("Dal Pakwan (Plate)", "dal pakwan; pakwan; sindhi dal pakwan", "chana dal 40, maida 50, oil 22, onion 10, tamarind 3, jaggery 3", 230, [("plate", 230)], "Two fried flour crisps with chana dal, onion and tamarind chutney")

# --------------------------------------------------------------------------
group("Breads")
dish("Dal Paratha", "dal parantha; dal ka paratha; chana dal paratha; moong dal paratha", "atta 45, moong 13, onion 4, ghee 4.5, masala 1", 96, sizes("paratha", 100, 75, 140), "Wheat paratha filled with spiced dal, cooked in 1 tsp ghee")
dish("Palak Paratha", "palak parantha; spinach paratha; bathua paratha; palak ka paratha", "atta 45, spinach 25, oil 4.5", 76, sizes("paratha", 75, 55, 105), "Wheat paratha with spinach in the dough, cooked in 1 tsp oil")
dish("Mix Veg Paratha", "veg paratha; vegetable paratha; mixed paratha; mixed veg paratha; gajar paratha; lauki paratha", "atta 45, potato 20, carrot 8, peas 8, cauliflower 8, ghee 4.5, masala 1", 100, sizes("paratha", 100, 75, 140), "Wheat paratha filled with mixed vegetables, cooked in 1 tsp ghee")
dish("Matar Paratha (Green Peas)", "matar paratha; matar parantha; peas paratha; matar ka paratha", "atta 45, peas 35, ghee 4.5, masala 1", 97, sizes("paratha", 100, 75, 140), "Wheat paratha filled with mashed peas, cooked in 1 tsp ghee")
dish("Cheese Paratha", "cheese parantha; cheese chilli paratha; cheese garlic paratha", "atta 45, cheese 25, butter 4.5", 90, sizes("paratha", 90, 70, 125), "Wheat paratha filled with 25 g cheese, cooked in 1 tsp butter")
dish("Keema Paratha", "kheema paratha; mutton keema paratha; chicken keema paratha; chicken paratha", "atta 45, mutton mince 35, onion 8, ghee 4.5, masala 1", 97, sizes("paratha", 100, 75, 140), "Wheat paratha filled with minced mutton, cooked in 1 tsp ghee")
dish("Mughlai Paratha (Egg and Keema)", "mughlai paratha; moglai paratha; moghlai paratha; baida roti", "maida 50, egg 50, mutton mince 25, onion 15, oil 15.8", 160, [("paratha", 160), ("half", 80)], "Flour paratha folded over egg and mince, shallow fried in 3.5 tsp oil")
dish("Kothu Parotta (with Egg)", "kothu parotta; kottu parotta; kothu roti; egg kothu parotta; kothu", "maida 55, egg 40, onion 30, tomato 20, oil 14.5, masala 3", 200, [("plate", 250), ("katori", 120)], "Shredded parotta tossed with egg, onion and gravy, 4 tsp oil per plate")
dish("Paneer Kulcha", "paneer stuffed kulcha; onion kulcha; pyaz kulcha; gobhi kulcha; masala kulcha", "maida 52, paneer 28, curd 6, butter 4.5", 104, sizes("kulcha", 105, 80, 135), "Stuffed tandoor bread with 28 g paneer, brushed with 1 tsp butter")
dish("Cheese Naan", "cheese garlic naan; stuffed naan; paneer naan; cheese chilli naan", "maida 55, cheese 26, curd 6, butter 4.5", 104, sizes("naan", 105, 80, 135), "Naan filled with 26 g cheese, brushed with 1 tsp butter")
dish("Keema Naan", "kheema naan; keema kulcha; keema stuffed naan", "maida 55, mutton mince 35, curd 6, butter 4.5", 106, sizes("naan", 105, 80, 135), "Naan filled with minced mutton, brushed with 1 tsp butter")
dish("Khasta Roti", "khasta roti; roghani roti; roghni naan", "atta 45, suji 5, ghee 9", 70, sizes("roti", 70, 55, 95), "Crisp tandoor roti with 2 tsp ghee in the dough")
dish("Sheermal (Sweet Saffron Bread)", "sheermal; shirmal; taftan; bakarkhani; baqarkhani", "maida 50, milk 25, ghee 9, sugar 4", 80, sizes("sheermal", 80, 60, 110), "Soft baked bread made with milk, a little sugar and 2 tsp ghee")
dish("Koki (Sindhi Onion Roti)", "koki; sindhi koki", "atta 50, onion 20, ghee 9, masala 1", 80, sizes("koki", 80, 60, 110), "Thick onion roti cooked in 2 tsp ghee")
dish("Dal Puri (Bedmi / Radhaballavi)", "dal puri; dal poori; bedmi puri; bedmi; bedai; radhaballavi; radhaballabhi; urad dal puri; stuffed puri", "atta 22, urad 7, oil 5.8, masala 1", 42, sizes("puri", 42, 30, 55), "Puri filled with spiced urad dal, deep fried, about 1.25 tsp oil soaked in")
dish("Masala Puri (Methi / Palak)", "masala poori; methi puri; methi poori; palak puri; palak poori; tikhi puri; tikhat puri", "atta 19, besan 2, methi 5, oil 4.6", 31, sizes("puri", 30, 20, 45), "Spiced puri with leaves in the dough, deep fried, about 1 tsp oil soaked in")
dish("Kuttu ki Puri (Buckwheat, for Fasts)", "kuttu puri; kuttu poori; kuttu ki poori; kuttu ki roti; kuttu paratha; vrat ki puri; singhare ki puri", "kuttu 20, potato 10, oil 5.5", 34, [("puri", 34)], "Buckwheat and potato puri, deep fried, about 1.25 tsp oil soaked in")
dish("Rajgira Paratha (Amaranth, for Fasts)", "rajgira paratha; rajgira roti; rajgira thepla; ramdana roti; amaranth roti", "amaranth flour 35, potato 20, ghee 4.5", 60, sizes("paratha", 60, 45, 80), "Amaranth flour and potato paratha cooked in 1 tsp ghee")
dish("Kachori Sabzi (Plate)", "kachori sabzi; kachori sabji; khasta kachori sabzi; kachori aloo", "#452 100, #423 150", 250, [("plate", 250)], "Two kachoris with a katori of potato gravy")
dish("Chole Kulche (Plate)", "chole kulche; chole kulcha; chhole kulche; matar kulcha; matar kulche; kulche chole", "#189 150, #497 140", 290, [("plate", 290)], "Two small kulchas with a katori of chole")

# --------------------------------------------------------------------------
group("Rice")
dish("Mushroom Biryani / Pulao", "mushroom biryani; mushroom pulao; mushroom rice; mushroom fried rice", "rice 44, mushroom 40, onion 15, curd 5, oil 6.8, masala 1", 150, RICE, "Basmati rice cooked with mushrooms and 1.5 tsp oil per katori")
dish("Paneer Biryani", "paneer dum biryani; paneer rice; paneer fried rice", "rice 40, paneer 35, onion 20, curd 8, oil 6.8, masala 2", 150, RICE, "Basmati rice with 35 g paneer and 1.5 tsp oil per katori")
dish("Kathal Biryani (Jackfruit)", "kathal biryani; jackfruit biryani; kathal pulao", "rice 40, raw jackfruit 45, onion 20, curd 8, oil 9, masala 2", 150, RICE, "Basmati rice with raw jackfruit and 2 tsp oil per katori")
dish("Corn Pulao", "corn rice; sweet corn rice; makai pulao; sweet corn pulao", "rice 44, corn 30, onion 10, oil 6.8", 150, RICE, "Basmati rice with sweet corn and 1.5 tsp oil per katori")
dish("Chana Pulao (Chickpea Rice)", "chana pulao; chole pulao; chana biryani; chickpea rice; kabuli chana pulao", "rice 38, chickpeas 13, onion 14, tomato 8, oil 6.8, masala 2", 150, RICE, "Basmati rice with chickpeas and 1.5 tsp oil per katori")
dish("Tawa Pulao (Mumbai Style)", "tawa pulao; tava pulao; pav bhaji pulao; mumbai pulao; bombay pulao", "rice 42, tomato 25, capsicum 15, peas 12, potato 12, onion 12, butter 9, masala 3", 150, RICE, "Rice tossed on a flat pan with vegetables, pav bhaji masala and 2 tsp butter per katori")
dish("Masale Bhaat (Maharashtrian Rice)", "masale bhaat; masale bhat; masala bhat; masala bhaat; masala rice; tendli bhaat", "rice 42, ivy gourd 20, peas 12, brinjal 10, cashew 3, coconut 4, oil 6.8, masala 3", 150, RICE, "Spiced rice with ivy gourd, peas and brinjal, 1.5 tsp oil per katori")
dish("Vangi Bath (Brinjal Rice)", "vangi bath; vangibath; vangi bhath; brinjal rice; kathirikai sadam", "rice 42, brinjal 40, onion 8, peanuts 3, oil 6.8, masala 3", 150, RICE, "Rice with spiced brinjal and 1.5 tsp oil per katori")
dish("Pudina Rice (Mint)", "pudina rice; mint rice; pudina pulao; coriander rice; kothamalli sadam; hariyali pulao; curry leaf rice", "rice 46, onion 10, coriander 12, coconut 3, oil 6.8", 150, RICE, "Rice tossed in ground mint and coriander with 1.5 tsp oil per katori")
dish("Schezwan Fried Rice", "schezwan rice; szechuan rice; szechwan fried rice; triple schezwan rice; chilli garlic rice; singapore rice", "rice 42, carrot 12, cabbage 15, beans 8, capsicum 8, schezwan sauce 12, soy sauce 3, oil 6.8", 150, RICE, "Rice with vegetables and hot schezwan sauce, 1.5 tsp oil per katori")
dish("Chicken Pulao (Yakhni)", "chicken pulao; chicken pulav; chicken yakhni pulao; murgh pulao", "rice 42, chicken 45, onion 12, curd 5, oil 6.8, masala 1", 150, RICE, "Basmati rice cooked in chicken stock with chicken and 1.5 tsp oil per katori")
dish("Chicken Mandi (with Rice)", "mandi; chicken mandi; mutton mandi; arabian mandi; chicken kabsa; kabsa", "rice 44, chicken 50, raisins 3, almonds 2, onion 10, ghee 6.8", 150, [("plate", 350), ("katori", 150)], "Smoky rice and roast chicken with nuts and 1.5 tsp ghee per katori")
dish("Mutton Pulao (Yakhni)", "mutton pulao; yakhni pulao; mutton yakhni pulao; tehari; gosht pulao", "rice 42, mutton 45, onion 12, curd 5, ghee 6.8", 150, RICE, "Basmati rice cooked in mutton stock with mutton and 1.5 tsp ghee per katori")
dish("Keema Biryani", "kheema biryani; keema pulao; kheema pulao; keema rice", "rice 40, mutton mince 42, onion 20, curd 6, oil 4.5, masala 2", 150, RICE, "Basmati rice layered with minced mutton, 1 tsp oil per katori")
dish("Prawn Biryani", "prawns biryani; jhinga biryani; prawn pulao; shrimp biryani; chemmeen biryani; prawn fried rice", "rice 40, prawn 45, onion 20, curd 8, oil 6.8, masala 2", 150, RICE, "Basmati rice layered with prawns, 1.5 tsp oil per katori")
dish("Fish Biryani", "machli biryani; meen biryani; fish pulao", "rice 40, surmai 50, onion 20, curd 8, oil 9, masala 2", 150, RICE, "Basmati rice layered with fried fish, 2 tsp oil per katori")
dish("Sambar Rice", "sambar sadam; sambhar rice; sambar bath; sambar chawal", "rice 26, toor 7, onion 8, carrot 8, drumstick 5, tomato 10, ghee 4.5, masala 2", 150, RICE, "Soft rice mixed with sambar and 1 tsp ghee per katori")
dish("Rasam Rice", "rasam sadam; rasam chawal; charu annam", "rice 28, toor 3, tomato 20, ghee 2.3, masala 1", 150, RICE, "Soft rice mixed with rasam and 0.5 tsp ghee per katori")
dish("Pakhala (Water Rice with Curd)", "pakhala; pakhala bhata; panta bhat; poita bhat; pazhaya sadam; fermented rice; water rice", "rice 28, curd 15", 200, [("bowl", 300), ("katori", 150)], "Cooked rice left in water overnight, with a spoon of curd")
dish("Palak Khichdi", "spinach khichdi; hariyali khichdi; palak dal khichdi", "rice 18, moong 12, spinach 35, onion 8, ghee 4.5", 150, RICE, "Rice and moong dal with spinach and 1 tsp ghee per katori")
dish("Bajra Khichdi (Millet)", "bajra khichdi; bajre ki khichdi; millet khichdi; jowar khichdi; bajre ka khichda", "bajra 24, moong 10, ghee 4.5, masala 1", 150, RICE, "Pearl millet and moong dal with 1 tsp ghee per katori")
dish("Kadhi Khichdi (Plate)", "kadhi khichdi; khichdi kadhi", "#182 120, #154 150", 270, [("plate", 270)], "A katori of moong khichdi with a small bowl of Gujarati kadhi")
dish("Samak Khichdi (Rice for Fasts)", "samak khichdi; samak rice; samak ke chawal; sama rice; vrat ke chawal; samvat rice; moraiyo; bhagar; varai", "samak 34, potato 30, peanuts 4, ghee 4.5", 150, RICE, "Barnyard millet with potato, peanuts and 1 tsp ghee per katori")
dish("Meethe Chawal (Zarda)", "zarda; meethe chawal; sweet rice; kesar rice; kesari bhat; gur wale chawal; narali bhat", "rice 40, sugar 22, raisins 3, cashew 3, ghee 6.8", 140, SWEET, "Sweet saffron rice with raisins and 1.5 tsp ghee per katori")
dish("Sweet Pongal (Sakkarai Pongal)", "sweet pongal; sakkarai pongal; chakkara pongal; chakkarai pongal; bellam pongal; meetha pongal", "rice 22, moong 7, jaggery 32, cashew 3, ghee 9", 150, SWEET, "Rice and moong dal cooked with jaggery and 2 tsp ghee per katori")

# --------------------------------------------------------------------------
group("Breakfast and South Indian")
dish("Idli Sambar (Plate)", "idli sambar; idli sambhar; idly sambar; sambar idli; idli sambar chutney", "#264 100, #180 150, #280 20", 270, [("plate (2 idlis)", 270)], "Two idlis with a katori of sambar and a spoon of coconut chutney")
dish("Podi Idli (Ghee and Spice Powder)", "podi idli; ghee podi idli; mini idli; masala idli; idli fry; fried idli; tawa idli", "#264 100, chana dal 3, urad 2, sesame 1, ghee 6.8", 113, [("plate (2 idlis)", 113)], "Two idlis tossed in spiced lentil powder and 1.5 tsp ghee")
dish("Ghee Roast Dosa (Paper Dosa)", "ghee roast dosa; paper dosa; ghee dosa; butter dosa; paper roast; ghee roast", "rice 34, urad 9, ghee 9", 85, [("dosa", 85)], "Large thin crisp dosa roasted in 2 tsp ghee")
dish("Onion Dosa", "onion masala dosa; onion rava dosa; onion roast; podi dosa", "rice 32, urad 8, onion 28, oil 6.8", 105, [("dosa", 105)], "Dosa with chopped onion pressed in, 1.5 tsp oil")
dish("Mysore Masala Dosa", "mysore dosa; benne dosa; benne masala dosa; davangere benne dosa", "rice 32, urad 8, potato 50, onion 12, chana dal 4, garlic 2, butter 11.3", 150, [("dosa", 150)], "Dosa with red garlic chutney, potato filling and 2.5 tsp butter")
dish("Paneer Dosa", "paneer masala dosa; paneer butter masala dosa; schezwan paneer dosa", "rice 32, urad 8, paneer 40, onion 15, tomato 10, oil 6.8", 145, [("dosa", 145)], "Dosa filled with 40 g spiced paneer, 1.5 tsp oil")
dish("Cheese Dosa", "cheese masala dosa; cheese corn dosa; cheese chilli dosa; jini dosa; pizza dosa", "rice 32, urad 8, cheese 28, butter 4.5", 105, [("dosa", 105)], "Dosa with 28 g cheese and 1 tsp butter")
dish("Egg Dosa", "muttai dosa; mutta dosa; anda dosa; egg uttapam; egg appam", "rice 32, urad 8, egg 50, onion 8, oil 4.5", 125, [("dosa", 125)], "Dosa with one egg spread on it, 1 tsp oil")
dish("Atta Dosa (Wheat)", "wheat dosa; atta dosa; godhuma dosa; atta cheela; atta chilla; wheat flour dosa; gehu ka cheela", "atta 35, onion 8, oil 4.5", 80, [("dosa", 80)], "Thin wheat flour pancake with onion and 1 tsp oil")
dish("Suji Uttapam (Rava)", "rava uttapam; suji uttapam; sooji uttapam; suji cheela; suji chilla; rava cheela; sooji cheela; suji pancake", "suji 35, curd 25, onion 20, tomato 15, capsicum 8, oil 4.5", 115, sizes("uttapam", 115, 80, 150), "Semolina and curd pancake with vegetables and 1 tsp oil")
dish("Rasam Vada", "rasa vada; rasam vadai", "#275 60, #181 120", 180, [("vada + rasam", 180)], "One fried urad vada left to soak in rasam")
dish("Mysore Bonda (Punugulu)", "mysore bonda; punugulu; goli baje; mangalore bajji; mysore bajji; ulundu bonda", "maida 26, curd 14, rice flour 4, oil 6.8", 52, [("bonda", 40), ("plate (4)", 160)], "Flour and curd dumplings, deep fried, about 4.5 tsp oil soaked in per plate")
dish("Ragi Mudde (Finger Millet Ball)", "ragi mudde; mudde; ragi sangati; ragi ball; ragi kali; kali", "ragi 48", 150, [("ball", 200), ("small ball", 120)], "Ragi flour cooked in water and rolled into a ball, no ghee")
dish("Uggani (Puffed Rice Upma)", "uggani; murmura upma; susla; borugula upma; mandakki oggarane; puffed rice upma", "murmura 28, onion 20, tomato 12, peanuts 3, oil 6.8", 100, [("katori", 100), ("plate", 180)], "Soaked puffed rice tossed with onion, peanuts and 1.5 tsp oil per katori")
dish("Bread Upma", "bread poha; masala bread; bread masala; bread usli", "bread 60, onion 25, tomato 25, peanuts 4, oil 6.8, masala 1", 120, DRY, "Bread pieces tossed with onion, tomato, peanuts and 1.5 tsp oil per katori")
dish("Dahi Chura (Flattened Rice and Curd)", "dahi chura; dahi chuda; chura dahi; dahi poha; doi chire; curd poha; gopalkala", "poha 35, curd 100, jaggery 12", 165, [("katori", 150), ("bowl", 250)], "Soaked flattened rice with curd and jaggery")
dish("Chura Matar (Banarasi Poha)", "chura matar; chuda matar; banarasi poha; matar poha; banarasi chura matar", "poha 36, peas 40, ghee 6.8, masala 1", 120, DRY, "Flattened rice with green peas and 1.5 tsp ghee per katori")
dish("Puttu Kadala (Plate)", "puttu kadala; puttu and kadala; puttu kadala curry", "#499 150, #190 150", 300, [("plate", 300)], "Puttu with a katori of black chickpea curry")
dish("Butter Toast", "toast butter; bread butter; bread toast; toast; buttered toast", "bread 50, butter 8", 52, [("plate (2 slices)", 52), ("slice", 26)], "Two toasted slices with 2 tsp butter")
dish("Bread Jam", "bread and jam; jam bread; jam toast; bread butter jam", "#383 28, #402 12", 40, [("slice", 40), ("plate (2 slices)", 80)], "One slice of bread with a heaped spoon of jam")
dish("Cheese Sandwich", "cheese toast; cheese grilled sandwich; grilled cheese sandwich; chilli cheese toast; cheese chutney sandwich", "bread 56, cheese 25, butter 6.8, tomato 10, cucumber 10", 100, [("sandwich", 100)], "Two slices with 25 g cheese and 1.5 tsp butter, grilled")
dish("Chicken Sandwich", "grilled chicken sandwich; chicken mayo sandwich; chicken club sandwich; club sandwich", "bread 56, chicken breast 55, mayonnaise 14, onion 5, cucumber 10", 122, [("sandwich", 122)], "Two slices with 40 g cooked chicken and 1 tbsp mayonnaise")

# --------------------------------------------------------------------------
group("Chicken")
dish("Chicken Tikka Masala", "murgh tikka masala; chicken tikka gravy; chicken tikka curry", "chicken 80, curd 12, tomato 45, onion 20, cream 10, cashew 3, butter 4.5, oil 4.5, masala 3", 150, GRAVY, "Grilled chicken in tomato and cream gravy with 1 tsp butter and 1 tsp oil per katori")
dish("Chicken Do Pyaza", "murgh do pyaza; chicken do pyaaza; chicken do piaza", "chicken 80, onion 60, tomato 25, oil 9, masala 3", 150, GRAVY, "Chicken with plenty of onion and 2 tsp oil per katori")
dish("Chicken Changezi / Handi", "chicken changezi; murgh changezi; chicken handi; murgh handi; handi chicken; chicken angara; chicken lababdar; chicken patiala; chicken maharani", "chicken 80, onion 25, tomato 25, curd 10, cream 8, cashew 5, milk 10, oil 9, masala 3", 150, GRAVY, "Chicken in a rich onion, tomato and cashew gravy with 2 tsp oil per katori")
dish("Murgh Malai / Kali Mirch (White Gravy)", "murgh malai; malai chicken; chicken malai; chicken kali mirch; murgh kali mirch; kali mirch chicken; afghani chicken; chicken afghani; chicken rezala; white chicken gravy", "chicken 80, curd 20, cream 12, cashew 8, onion 20, oil 6.8, masala 2", 150, GRAVY, "Chicken in white curd, cream and cashew gravy with 1.5 tsp oil per katori")
dish("Methi Chicken", "chicken methi; murgh methi; methi murgh; methi malai chicken", "chicken 80, methi 25, onion 25, tomato 15, curd 10, oil 9, masala 3", 150, GRAVY, "Chicken with fenugreek leaves and 2 tsp oil per katori")
dish("Chicken Chettinad / Kolhapuri", "chicken chettinad; chettinad chicken; chettinadu chicken; chicken kolhapuri; kolhapuri chicken; chicken xacuti; xacuti; saoji chicken", "chicken 80, onion 30, tomato 25, dry coconut 5, oil 9, masala 5", 150, GRAVY, "Chicken in a hot roasted spice and coconut gravy with 2 tsp oil per katori")
dish("Kerala Chicken Curry (Coconut)", "kerala chicken curry; nadan kozhi curry; nadan chicken curry; varutharacha chicken; varutharacha kozhi curry; kozhi curry; malabar chicken curry; coconut chicken curry", "chicken 75, onion 30, tomato 10, coconut milk 25, coconut 5, oil 6.8, masala 3", 150, GRAVY, "Chicken in coconut gravy with 1.5 tsp coconut oil per katori")
dish("Chicken Stew (Kerala Ishtu)", "chicken stew; chicken ishtu; kerala chicken stew", "chicken 60, potato 30, carrot 15, onion 15, coconut milk 35, oil 2.3", 150, GRAVY, "Chicken, potato and carrot in thin coconut milk with 0.5 tsp coconut oil per katori")
dish("Chicken Vindaloo", "vindaloo; goan chicken vindaloo; murgh vindaloo", "chicken 85, onion 30, tomato 10, garlic 4, oil 9, masala 5", 150, GRAVY, "Chicken in a hot vinegar and garlic gravy with 2 tsp oil per katori")
dish("Murgh Musallam", "chicken musallam; whole chicken masala; stuffed whole chicken", "chicken 115, egg 8, cashew 5, curd 12, onion 20, ghee 9, masala 3", 150, GRAVY, "Whole chicken cooked in nut and curd gravy, 2 tsp ghee per katori")
dish("Chicken Ghee Roast (Mangalorean)", "chicken ghee roast; ghee roast chicken; mangalorean ghee roast", "chicken 110, curd 10, ghee 13.5, masala 6", 120, DRY, "Chicken roasted in red spice paste with 3 tsp ghee per katori")
dish("Pepper Chicken (Dry)", "pepper chicken dry; chicken pepper fry; milagu kozhi; chicken sukka; chicken varuval; kerala chicken roast; andhra chicken fry; kodi vepudu", "chicken 120, onion 35, oil 9, masala 5", 120, DRY, "Chicken cooked dry with onion, black pepper and 2 tsp oil per katori")
dish("Chicken Manchurian", "chicken manchurian dry; chicken manchurian gravy", "chicken 70, cornflour 8, maida 5, onion 15, capsicum 10, soy sauce 5, chilli sauce 8, oil 11.3", 150, GRAVY, "Fried chicken pieces in garlic and soy sauce, 2.5 tsp oil per katori")
dish("Garlic / Lemon Chicken (Indo-Chinese)", "garlic chicken; lemon chicken; schezwan chicken; dragon chicken; honey chilli chicken; honey chicken; hot garlic chicken; kung pao chicken; ginger chicken", "chicken 80, cornflour 9, egg 5, sugar 3, garlic 4, soy sauce 5, chilli sauce 10, oil 10.5", 140, GRAVY, "Fried chicken in a sticky garlic or lemon sauce, 2.5 tsp oil per katori")
dish("Chicken Pakora", "chicken pakoda; chicken bhajiya; chicken fritters", "chicken 80, besan 18, cornflour 4, curd 5, oil 10.5, masala 2", 100, [("plate", 150), ("piece", 20)], "Chicken in gram flour batter, deep fried, about 3.5 tsp oil soaked in per plate")
dish("Chicken Nuggets / Popcorn Chicken", "chicken nuggets; popcorn chicken; chicken popcorn; chicken fingers; chicken strips; chicken tenders; nuggets", "chicken 60, breadcrumbs 14, maida 5, egg 5, oil 10", 85, [("plate (6)", 108), ("nugget", 18)], "Breaded chicken pieces, deep fried, about 3 tsp oil soaked in per plate")
dish("Chicken Cutlet", "chicken tikki; chicken patty; chicken chop; chicken croquette", "chicken 45, potato 30, breadcrumbs 9, egg 5, onion 5, oil 7", 80, [("cutlet", 60)], "Minced chicken and potato patty in breadcrumbs, shallow fried in about 1 tsp oil")

# --------------------------------------------------------------------------
group("Mutton and other meat")
dish("Mutton Korma", "mutton qorma; gosht korma; lamb korma; mutton rezala; mutton handi", "mutton 90, curd 20, onion 30, cashew 6, ghee 9, masala 3", 150, GRAVY, "Mutton in curd and cashew gravy with 2 tsp ghee per katori")
dish("Laal Maas (Rajasthani Mutton)", "laal maas; lal maas; rajasthani mutton; mutton kolhapuri; kolhapuri mutton; tambda rassa; saoji mutton", "mutton 95, curd 15, onion 25, garlic 5, ghee 11.3, masala 5", 150, GRAVY, "Mutton in a hot red chilli gravy with 2.5 tsp ghee per katori")
dish("Kosha Mangsho (Bengali Mutton)", "kosha mangsho; mutton kosha; mutton kasha; kasha mangsho; bhuna mutton; mutton bhuna; bhuna gosht", "mutton 95, onion 50, potato 20, curd 10, oil 11.3, masala 4", 150, GRAVY, "Mutton cooked slowly with onion till thick, 2.5 tsp mustard oil per katori")
dish("Mutton Sukka / Fry", "mutton sukka; mutton fry; mutton chukka; mutton pepper fry; mutton roast; mutton sukha; mutton varuval; mutton dry", "mutton 120, onion 30, dry coconut 4, oil 9, masala 4", 120, DRY, "Mutton cooked dry with onion, coconut and 2 tsp oil per katori")
dish("Mutton Chops", "mutton chaap; mutton champ; lamb chops; burra kebab; barra kebab; champ masala", "mutton 130, curd 12, oil 6, masala 3", 100, [("plate", 150), ("chop", 50)], "Chops in curd and spices, grilled with 2 tsp oil per plate, weighed without the bone")
dish("Boti Kebab (Mutton Tikka)", "boti kebab; boti kabab; mutton tikka; mutton boti; lamb tikka", "mutton 125, curd 12, oil 4.5, masala 2", 100, [("plate", 150), ("piece", 25)], "Mutton pieces in curd and spices, grilled with 1.5 tsp oil per plate")
dish("Shami Kebab", "shami kabab; shaami kebab; mutton shami kebab; chicken shami kebab", "mutton mince 55, chana dal 10, egg 5, onion 5, oil 4, masala 1", 65, [("kebab", 45), ("plate (4)", 180)], "Mince and chana dal patty, shallow fried in about 0.5 tsp oil")
dish("Galouti Kebab", "galouti kabab; galawati kebab; galawat; tunday kebab; tunde kabab; kakori kebab", "mutton mince 65, roasted chana 5, cashew 3, ghee 6, masala 2", 72, [("kebab", 35), ("plate (4)", 140)], "Very soft minced mutton patty, fried in about 0.5 tsp ghee")
dish("Nihari", "nalli nihari; nahari; mutton nihari", "mutton 75, atta 4, onion 12, ghee 6.8, masala 3", 150, GRAVY, "Mutton cooked overnight in a thick spiced gravy with 1.5 tsp ghee per katori")
dish("Haleem", "mutton haleem; chicken haleem; hyderabadi haleem; khichda; daleem", "mutton 50, daliya 12, chana dal 5, masoor 3, onion 10, ghee 9, masala 2", 150, GRAVY, "Mutton, broken wheat and dal pounded together with 2 tsp ghee per katori")
dish("Keema Pav (Plate)", "keema pav; kheema pav; keema pao; kheema pao", "#431 150, #384 90, butter 4.5", 245, [("plate", 245)], "A katori of minced mutton with two pavs toasted in 1 tsp butter")
dish("Paya (Trotters Soup)", "paya; paya soup; paaya; aatukaal paya; trotters; kharode", "trotters 40, onion 12, oil 3.6, masala 2", 200, [("bowl", 250), ("katori", 150)], "Goat trotters in a thin spiced broth, 1 tsp oil per bowl")
dish("Kaleji Fry (Liver)", "kaleji; kaleji fry; kaleji masala; liver fry; liver; chicken liver; mutton liver; liver masala", "liver 110, onion 35, tomato 15, oil 9, masala 3", 120, DRY, "Goat or chicken liver fried with onion and 2 tsp oil per katori")
dish("Bheja Fry (Brain Masala)", "bheja fry; bheja masala; bheja; brain fry; mutton brain; maghaz", "goat brain 100, onion 30, tomato 20, oil 9, masala 3", 120, DRY, "Goat brain cooked with onion, tomato and 2 tsp oil per katori")
dish("Keema Samosa", "kheema samosa; mutton samosa; chicken samosa; lukhmi", "maida 26, mutton mince 28, onion 10, oil 9.5, masala 1", 65, [("samosa", 65), ("small samosa", 30)], "Samosa filled with minced mutton, deep fried, about 2 tsp oil soaked in")
dish("Pork Vindaloo", "pork curry; goan pork; pork masala; pork fry; pandi curry; sorpotel", "pork 100, onion 25, garlic 5, oil 4.5, masala 5", 150, GRAVY, "Pork in a hot vinegar and garlic gravy with 1 tsp oil per katori")
dish("Duck Curry", "duck roast; kerala duck curry; tharavu curry; duck masala; duck", "duck 90, onion 30, coconut milk 20, oil 6.8, masala 3", 150, GRAVY, "Duck in a light coconut gravy with 1.5 tsp oil per katori")

# --------------------------------------------------------------------------
group("Fish and seafood")
dish("Machher Jhol (Light Fish Curry)", "machher jhol; macher jhol; maacher jhol; fish jhol; bengali fish curry; masor tenga; machli ka jhol; assamese fish curry", "rohu 75, potato 25, tomato 15, oil 6.8, masala 2", 150, GRAVY, "Rohu and potato in a thin gravy with 1.5 tsp mustard oil per katori")
dish("Machher Kalia (Rich Fish Curry)", "machher kalia; macher kalia; rui kalia; katla kalia; doi maach; doi mach; dahi machli", "rohu 90, onion 25, tomato 15, curd 15, oil 11.3, masala 3", 150, GRAVY, "Fried rohu in a thick onion and curd gravy with 2.5 tsp oil per katori")
dish("Shorshe Ilish (Hilsa in Mustard)", "shorshe ilish; sorshe ilish; ilish; hilsa; hilsa curry; ilish bhapa; bhapa ilish; mustard fish; sarson machli", "hilsa 100, mustard seeds 7, oil 6.8, green chilli 2", 150, GRAVY, "Hilsa, an oily fish, in ground mustard with 1.5 tsp mustard oil per katori")
dish("Goan Fish Curry (Coconut)", "goan fish curry; goa fish curry; malvani fish curry; mangalorean fish curry; mangalore fish curry; coconut fish curry", "surmai 75, coconut 16, onion 12, tamarind 3, oil 4.5, masala 3", 150, GRAVY, "Fish in ground coconut and tamarind gravy with 1 tsp oil per katori")
dish("Meen Moilee (Fish in Coconut Milk)", "meen moilee; fish moilee; fish molee; meen molly; fish molly", "surmai 80, coconut milk 45, onion 15, tomato 8, oil 4.5", 150, GRAVY, "Fish in mild coconut milk gravy with 1 tsp coconut oil per katori")
dish("Patrani Machhi / Pollichathu (Banana Leaf)", "patrani machhi; patra ni machhi; karimeen pollichathu; meen pollichathu; fish in banana leaf; paturi; machher paturi; karimeen", "surmai 110, coconut 10, onion 20, oil 6.8, masala 3", 125, [("piece", 125)], "Fish in spice and coconut paste, cooked in a banana leaf with 1.5 tsp oil")
dish("Amritsari Fish (Fried)", "amritsari fish; amritsari machli; fish pakora; fish pakoda; machli pakora; fish koliwada; batter fried fish", "surmai 100, besan 14, rice flour 4, curd 4, oil 9.5, masala 2", 105, [("plate", 150), ("piece", 35)], "Fish in gram flour batter, deep fried, about 3 tsp oil soaked in per plate")
dish("Bangda Fry (Mackerel)", "bangda fry; bangda; mackerel fry; mackerel; ayala fry; bangude fry; tawa bangda", "mackerel 120, suji 6, oil 6.8, masala 3", 110, [("fish", 110)], "One mackerel in spices and a little semolina, pan fried in 1.5 tsp oil, weighed without bones")
dish("Sardine Fry (Mathi)", "sardine fry; mathi fry; mathi; sardine; tarli fry; pedvey; mathi curry", "sardine 115, rice flour 4, oil 7.5, masala 2", 100, [("plate", 120), ("fish", 30)], "Small sardines in spices, pan fried in 2 tsp oil per plate")
dish("Bombil Fry (Bombay Duck)", "bombil fry; bombil; bombay duck; bombay duck fry; bombil rava fry", "bombay duck 130, suji 12, rice flour 4, oil 10.5, masala 2", 105, [("plate (3)", 135), ("piece", 45)], "Bombil in a semolina coat, shallow fried, 3 tsp oil per plate")
dish("Fish Fingers", "fish finger; fish sticks; breaded fish; fish popcorn", "surmai 60, breadcrumbs 14, maida 5, egg 5, oil 8.5", 85, [("plate (6)", 180), ("finger", 30)], "Breaded fish strips, deep fried, about 4 tsp oil soaked in per plate")
dish("Fish Cutlet", "fish chop; machher chop; macher chop; fish tikki; fish patty; meen cutlet", "rohu 40, potato 35, onion 8, breadcrumbs 9, egg 4, oil 7", 85, [("cutlet", 60)], "Fish and potato patty in breadcrumbs, shallow fried in about 1 tsp oil")
dish("Prawn Curry (Coconut Milk)", "prawn curry; prawn malai curry; chingri malai curry; chemmeen curry; jhinga curry; shrimp curry; goan prawn curry; kolambi curry; prawn gravy", "prawn 85, coconut milk 40, onion 20, oil 6.8, masala 2", 150, GRAVY, "Prawns in coconut milk gravy with 1.5 tsp oil per katori")
dish("Prawn Fry", "fried prawns; golden fried prawns; prawn koliwada; prawns koliwada; jhinga fry; prawn 65; chemmeen fry; kolambi fry", "prawn 100, cornflour 8, besan 5, oil 10.7, masala 2", 95, [("plate", 120), ("prawn", 12)], "Prawns in a thin spiced coat, deep fried, about 3 tsp oil soaked in per plate")
dish("Crab Masala", "crab curry; crab; crab roast; kekda; nandu masala; kurlya; njandu curry", "crab 90, onion 30, tomato 25, coconut 8, oil 9, masala 4", 150, GRAVY, "Crab meat in coconut masala with 2 tsp oil per katori, weighed without the shell")
dish("Squid Fry (Calamari)", "squid fry; squid; calamari; squid roast; koonthal; koonthal roast; kanava", "squid 130, onion 20, coconut 5, oil 9, masala 3", 120, DRY, "Squid rings fried with onion, coconut and 2 tsp oil per katori")

# --------------------------------------------------------------------------
group("Soups")
dish("Tomato Soup", "soup; cream of tomato soup; tomato shorba; tamatar ka shorba; tamatar soup", "tomato 130, onion 10, cornflour 4, sugar 3, cream 5, butter 4.5", 200, SOUP, "Tomato soup thickened with cornflour, with a spoon of cream and 1 tsp butter per bowl")
dish("Sweet Corn Soup (Veg)", "sweet corn soup; veg sweet corn soup; corn soup; sweetcorn soup; veg corn soup", "corn 40, carrot 10, cornflour 7, sugar 2, oil 1.2", 200, SOUP, "Crushed corn and vegetables thickened with cornflour, 0.25 tsp oil per bowl")
dish("Chicken Sweet Corn Soup", "chicken corn soup; chicken manchow soup; chicken hot and sour soup; chicken sweetcorn soup", "corn 35, chicken breast 25, egg 8, cornflour 7, oil 1.2", 200, SOUP, "Corn, chicken shreds and egg thickened with cornflour, 0.25 tsp oil per bowl")
dish("Hot and Sour Soup (Veg)", "hot and sour soup; hot n sour soup; hot & sour soup; veg hot and sour soup", "cabbage 12, carrot 12, mushroom 10, beans 6, tofu 5, cornflour 8, soy sauce 5, chilli sauce 5, oil 2.3", 200, SOUP, "Vegetables in a spicy, sour broth thickened with cornflour, 0.5 tsp oil per bowl")
dish("Manchow Soup (with Fried Noodles)", "manchow soup; veg manchow soup; manchow; manchao soup", "cabbage 12, carrot 10, beans 8, capsicum 6, garlic 3, cornflour 8, soy sauce 5, vermicelli 7, oil 4.5", 200, SOUP, "Garlic and soy broth with vegetables and crisp noodles on top, 1 tsp oil per bowl")
dish("Clear Vegetable Soup", "clear soup; veg clear soup; vegetable soup; veg soup; lemon coriander soup; mix veg soup; cabbage soup; lauki soup", "carrot 15, cabbage 15, beans 10, mushroom 8, cornflour 2, oil 1.2", 200, SOUP, "Vegetables in a thin broth with 0.25 tsp oil per bowl")
dish("Mushroom Soup (Cream)", "mushroom soup; cream of mushroom soup; broccoli soup; cream of broccoli soup; almond broccoli soup", "mushroom 45, onion 8, maida 6, milk 60, cream 8, butter 4.5", 200, SOUP, "Mushrooms in a milk and cream base with 1 tsp butter per bowl")
dish("Palak Soup (Spinach)", "palak soup; spinach soup; palak shorba; cream of spinach soup", "spinach 80, onion 10, milk 30, maida 2, butter 2.3", 200, SOUP, "Spinach with a little milk and 0.5 tsp butter per bowl")
dish("Dal Soup (Mulligatawny)", "dal soup; dal shorba; lentil soup; mulligatawny; mulligatawny soup; moong soup; dal ka pani; dal pani", "masoor 14, carrot 10, onion 8, coconut milk 5, oil 2.3", 200, SOUP, "Thin red lentil soup with 0.5 tsp oil per bowl")
dish("Mutton Soup (Shorba)", "mutton soup; mutton shorba; shorba; yakhni; bone soup; bone broth; mutton bone soup", "mutton 25, onion 10, oil 2.3, masala 2", 200, SOUP, "Thin mutton broth with a little meat and 0.5 tsp oil per bowl")

# --------------------------------------------------------------------------
group("Indo-Chinese")
dish("Chilli Potato (Honey Chilli)", "chilli potato; chili potato; honey chilli potato; dry chilli potato; crispy chilli potato", "potato 110, cornflour 10, honey 8, chilli sauce 10, capsicum 10, oil 13.5", 130, [("katori", 130), ("plate", 200)], "Fried potato fingers in a sweet and hot sauce, 3 tsp oil soaked in per katori")
dish("Chilli Mushroom", "mushroom chilli; mushroom manchurian; crispy mushroom; mushroom 65; garlic mushroom", "mushroom 110, cornflour 9, maida 5, onion 15, capsicum 12, chilli sauce 8, soy sauce 4, oil 9", 130, [("katori", 130), ("plate", 200)], "Fried mushrooms with onion and capsicum in soy sauce, 2 tsp oil per katori")
dish("Crispy Corn", "crispy fried corn; corn salt and pepper; crispy baby corn; chilli baby corn; baby corn manchurian", "corn 90, cornflour 12, rice flour 3, oil 10.5", 95, [("plate", 150), ("katori", 90)], "Corn kernels in a thin coat, deep fried, about 3.5 tsp oil soaked in per plate")
dish("Schezwan Noodles", "schezwan hakka noodles; szechuan noodles; chilli garlic noodles; singapore noodles; garlic noodles", "vermicelli 38, cabbage 15, carrot 12, capsicum 10, schezwan sauce 14, oil 6.8", 150, RICE, "Noodles tossed with vegetables and hot schezwan sauce, 1.5 tsp oil per katori")
dish("American Chopsuey", "chopsuey; chop suey; veg chopsuey; chinese bhel; crispy noodles", "vermicelli 30, cabbage 20, carrot 12, capsicum 10, onion 12, tomato 20, sugar 5, cornflour 5, oil 10.8", 180, [("plate", 300), ("katori", 150)], "Crisp fried noodles in a sweet and sour vegetable sauce, 4 tsp oil per plate")

# --------------------------------------------------------------------------
group("Snacks and chaat")
dish("Aloo Pakora", "aloo pakoda; aloo bhajiya; aloo bajji; potato bajji; potato pakora; aloo ke pakode; baingan pakora; brinjal bajji; vazhakkai bajji", "potato 55, besan 20, rice flour 3, oil 10.8, masala 1", 80, [("plate", 100), ("pakora", 20)], "Potato slices in gram flour batter, deep fried, about 3 tsp oil soaked in per plate")
dish("Gobhi Pakora (Mixed Veg)", "gobhi pakora; gobi pakora; gobhi pakoda; gobi bajji; veg pakora; mix veg pakora; mix pakora; vegetable pakora; gobi 65", "cauliflower 60, besan 20, rice flour 4, oil 10.8, masala 1", 80, [("plate", 100), ("pakora", 20)], "Cauliflower in gram flour batter, deep fried, about 3 tsp oil soaked in per plate")
dish("Methi Pakora (Gota)", "methi pakora; methi pakoda; methi gota; methi na gota; gota; methi bhajiya", "besan 28, suji 3, methi 16, oil 10.5, masala 1", 78, [("plate", 100), ("pakora", 20)], "Fenugreek and gram flour fritters, deep fried, about 3 tsp oil soaked in per plate")
dish("Moong Dal Pakora", "moong dal pakoda; mangode; moongode; moong bhajiya; dal pakora; dal vada gujarati; dalwada; ram ladoo; moong dal vada", "moong 40, onion 10, oil 10.1, masala 1", 90, [("plate", 100), ("pakora", 20)], "Ground moong dal fritters, deep fried, about 2.5 tsp oil soaked in per plate")
dish("Bread Roll (Potato Stuffed)", "bread roll; aloo bread roll; bread rolls; stuffed bread roll", "bread 28, potato 35, oil 9, masala 1", 75, [("roll", 75)], "Bread rolled around spiced potato, deep fried, about 2 tsp oil soaked in")
dish("Veg Frankie / Kathi Roll", "veg frankie; veg roll; veg kathi roll; vegetable roll; aloo roll; aloo frankie; veg wrap; soya roll", "maida 42, potato 45, carrot 8, cabbage 12, onion 12, mayonnaise 6, chilli sauce 6, oil 9", 150, [("roll", 150)], "Flour roti rolled around potato and vegetables, 2 tsp oil")
dish("Veg Puff (Patties)", "veg puff; veg patties; vegetable puff; vegetable patties; aloo patties; aloo puff; patties; curry puff; paneer puff; paneer patties", "maida 32, ghee 14, potato 32, peas 5, onion 5, oil 2, masala 1", 90, [("puff", 90)], "Bakery puff pastry with a potato filling")
dish("Chicken Puff", "chicken patties; chicken pattice; mutton puff; meat puff", "maida 32, ghee 14, chicken 28, onion 12, oil 2, masala 1", 90, [("puff", 90)], "Bakery puff pastry with a chicken filling")
dish("Egg Puff", "egg patties; mutta puff; muttai puff; anda puff", "maida 32, ghee 14, egg 25, onion 20, oil 3, masala 1", 95, [("puff", 95)], "Bakery puff pastry with half a hard-cooked egg and onion masala")
dish("Pyaz Kachori (Onion)", "pyaz kachori; pyaaz kachori; pyaz ki kachori; onion kachori; jodhpuri kachori", "maida 34, ghee 5, onion 35, besan 5, oil 10.5, masala 2", 90, [("kachori", 90)], "Large crisp kachori with onion filling, deep fried")
dish("Matar Kachori (Green Peas)", "matar kachori; matar ki kachori; peas kachori; koraishutir kochuri; lilva kachori", "maida 26, peas 28, ghee 3, oil 8.5, masala 1", 65, [("kachori", 65), ("small kachori", 40)], "Kachori filled with green peas, deep fried")
dish("Raj Kachori", "raj kachori chaat; kachori chaat; basket chaat; tokri chaat; katori chaat", "suji 10, maida 10, potato 30, whole moong 6, curd 70, sev 8, sugar 8, tamarind 4, oil 9", 180, [("piece", 180)], "One large crisp shell filled with potato, moong, curd, sweet chutney and sev")
dish("Aloo Tikki Chaat", "tikki chaat; aloo tikki chole; tikki chole; dahi tikki", "#304 120, curd 45, onion 10, sev 6, sugar 5, tamarind 3", 190, [("plate", 190)], "Two potato tikkis with curd, sweet and green chutney and sev")
dish("Samosa Chaat", "samosa chole; samosa chana; samosa ragda", "#297 80, #189 80, curd 35, sev 5, sugar 4, tamarind 2", 205, [("plate", 205)], "One samosa broken up with chole, curd, chutney and sev")
dish("Ragda Pattice", "ragda patties; ragda pattis; ragda chaat", "#304 110, split peas 30, oil 3, onion 10, sev 6, sugar 4, tamarind 2", 255, [("plate", 255)], "Two potato patties under white peas curry with chutney and sev")
dish("Chana Jor Garam", "chana jor; chana chor garam; masala chana; chatpata chana", "roasted chana 40, onion 12, tomato 12, oil 1.2", 65, [("katori", 65), ("handful", 30)], "Flattened roasted chana with onion, tomato, lemon and a few drops of oil")
dish("Fruit Chaat", "fruit salad; fruit bowl; mixed fruit; mix fruit; fruit plate; cut fruit", "apple 45, banana 40, papaya 35, pomegranate 15, guava 20", 155, [("katori", 150), ("bowl", 250)], "Mixed cut fruit with chaat masala and lemon, no sugar")
dish("Kosambari (Moong Dal Salad)", "kosambari; koshambari; kosumalli; moong dal salad", "moong 16, cucumber 50, carrot 20, coconut 8, oil 2.3", 120, DRY, "Soaked moong dal with cucumber, carrot and coconut, 0.5 tsp oil per katori")
dish("Veg Cutlet", "vegetable cutlet; vegetable chop; veg patty; veg tikki; beetroot cutlet; poha cutlet", "potato 45, carrot 8, peas 8, beetroot 8, breadcrumbs 8, maida 3, oil 6.5", 78, [("cutlet", 60)], "Mixed vegetable patty in breadcrumbs, shallow fried in about 1 tsp oil")
dish("Hara Bhara Kabab", "hara bhara kebab; harabhara kabab; palak kebab; veg kebab; veg kabab; veg seekh kebab", "spinach 25, peas 20, potato 32, besan 5, cornflour 2, oil 4.5", 62, [("kebab", 35), ("plate (4)", 140)], "Spinach, peas and potato patty, shallow fried in about 0.5 tsp oil")
dish("Dahi ke Kebab", "dahi kebab; dahi ke kabab; dahi kabab; dahi ke sholay; curd kebab", "hung curd 45, paneer 10, besan 5, breadcrumbs 5, cashew 2, onion 5, oil 6", 70, [("kebab", 40), ("plate (4)", 160)], "Soft hung curd patty, shallow fried in about 0.75 tsp oil")
dish("Patra (Alu Vadi)", "patra; alu vadi; aluvadi; patrode; pathrode; arbi ke patte; colocasia rolls; rikwach", "taro leaves 40, besan 26, jaggery 5, tamarind 3, sesame 2, oil 6.8, masala 1", 100, [("plate", 100), ("piece", 25)], "Rolled colocasia leaves with gram flour, sliced and tossed in 1.5 tsp oil per plate")
dish("Kothimbir Vadi (Coriander Cakes)", "kothimbir vadi; kothimbir wadi; coriander vadi; kothmir vadi", "coriander 35, besan 26, rice flour 4, peanuts 3, oil 8.5, masala 1", 90, [("plate", 100), ("piece", 25)], "Coriander and gram flour cakes, shallow fried in 2 tsp oil per plate")
dish("Muthiya (Gujarati Dumplings)", "muthiya; muthia; doodhi muthia; dudhi muthia; methi muthia; lauki muthia", "atta 24, besan 10, suji 5, lauki 40, curd 6, sesame 1, oil 4.5, masala 1", 100, [("plate", 120), ("piece", 20)], "Bottle gourd and flour rolls cooked in steam, then tossed in 1 tsp oil per plate")
dish("Sev Khamani", "sev khamni; amiri khaman; surti khaman; locho; surti locho", "chana dal 35, sev 8, sugar 3, coconut 3, oil 6.8", 120, [("katori", 120), ("plate", 180)], "Crumbled, tempered chana dal with sev on top, 1.5 tsp oil per katori")
dish("Masala Papad", "papad masala; masala papadum; papad salad", "papad 13, onion 15, tomato 15, oil 2.3", 45, [("papad", 45)], "One fried papad with chopped onion, tomato and lemon")
dish("Poha Chivda / Namkeen Mixture", "chivda; chiwda; poha chivda; mixture; namkeen mixture; madras mixture; bombay mix; chevda; chanachur; dalmoth", "poha 45, peanuts 14, roasted chana 5, sev 14, sugar 2, oil 16, masala 1", 95, [("handful", 30), ("katori", 50)], "Fried flattened rice with peanuts, roasted chana and sev")
dish("Bhakarwadi", "bakarwadi; bhakharwadi; bhakarvadi", "besan 22, maida 22, dry coconut 5, sesame 4, sugar 8, oil 18, masala 4", 84, [("piece", 12), ("handful", 36)], "Crisp fried spirals with a sweet and spicy coconut filling")
dish("Shakarpara (Sweet)", "shakarpara; shakkarpara; shankarpali; shankarpale; khurma", "maida 48, sugar 22, ghee 6, oil 12", 88, [("handful", 30), ("piece", 6)], "Sweet flour diamonds, deep fried")
dish("Khari Biscuit (Puff)", "khari; khari biscuit; puff biscuit; fen biscuit", "maida 58, ghee 30", 92, [("piece", 15)], "Flaky salted bakery biscuit made with a lot of fat")

# --------------------------------------------------------------------------
group("Chutneys and sides")
dish("Fruit Raita (Pineapple)", "pineapple raita; fruit raita; mix fruit raita; anar raita; pomegranate raita", "curd 100, pineapple 40, sugar 5", 145, [("katori", 150), ("small katori", 100)], "Curd with pineapple and a spoon of sugar")
dish("Imli Chutney (Sweet Tamarind)", "imli chutney; imli ki chutney; saunth; sonth; tamarind chutney; khajur imli chutney; meethi chutney; sweet chutney", "tamarind 18, jaggery 40, dates 12", 110, [("tbsp", 15), ("tsp", 5)], "Tamarind, jaggery and dates cooked thick")
dish("Lahsun Chutney (Dry Garlic Coconut)", "lahsun chutney; lahsun ki chutney; lasun chutney; garlic chutney; dry garlic chutney; vada pav chutney", "dry coconut 35, garlic 20, peanuts 18, oil 3, masala 10", 82, [("tbsp", 8), ("tsp", 3)], "Dry chutney of garlic, dried coconut, peanuts and red chilli")
dish("Idli Podi (Gunpowder)", "idli podi; podi; gunpowder; milagai podi; molagapodi; karam podi; chutney powder; chutney pudi; paruppu podi", "chana dal 35, urad 30, sesame 14, masala 8", 83, [("tbsp", 10), ("tsp", 4)], "Roasted dal, sesame and chilli powder, dry")
dish("Thecha (Green Chilli and Peanut)", "thecha; mirchi thecha; kharda; hirvi mirchi thecha", "green chilli 45, garlic 10, peanuts 22, oil 9", 70, [("tbsp", 16), ("tsp", 6)], "Pounded green chillies, garlic and peanuts fried in oil")
dish("Schezwan Chutney", "schezwan sauce; szechuan sauce; schezwan; chilli garlic chutney", "garlic 12, tomato 25, sugar 5, oil 14, masala 8", 85, [("tbsp", 16), ("tsp", 5)], "Red chilli and garlic sauce cooked in oil")
dish("Aam ki Launji (Sweet Mango Chutney)", "aam ki launji; launji; chunda; chhunda; mango chutney; sweet mango pickle; gor keri; aam murabba", "raw mango 60, sugar 45, oil 1, masala 1", 95, [("tbsp", 18), ("tsp", 6)], "Raw mango cooked with sugar and spices")
dish("Amla Murabba", "murabba; amla candy; gajar murabba; apple murabba", "amla 40, sugar 58", 90, [("piece", 35)], "Gooseberry kept in thick sugar syrup")

# --------------------------------------------------------------------------
group("Sweets")
dish("Rabdi", "rabri; lachha rabdi; malai rabdi; sitaphal rabdi", "full cream milk 260, sugar 14", 120, HALWA, "Full cream milk boiled down till thick, with sugar")
dish("Basundi", "doodhpak; kesar basundi; sitaphal basundi; doodh pak", "full cream milk 190, sugar 13, almonds 2", 130, SWEET, "Full cream milk boiled down by a third, with sugar")
dish("Makhana Kheer", "makhane ki kheer; phool makhana kheer; makhana payasam", "makhana 9, milk 160, sugar 12, almonds 2, ghee 2.3", 150, SWEET, "Fox nuts simmered in milk with sugar and 0.5 tsp ghee per katori")
dish("Sabudana Kheer", "sago kheer; sabudana payasam; javvarisi payasam; sago payasam", "sabudana 14, milk 140, sugar 14, cashew 2", 150, SWEET, "Sago pearls simmered in milk with sugar")
dish("Lauki / Gajar ki Kheer", "lauki kheer; lauki ki kheer; gajar kheer; gajar ki kheer; carrot kheer; carrot payasam; dudhi kheer", "milk 140, lauki 30, carrot 20, sugar 14, almonds 2", 150, SWEET, "Grated bottle gourd or carrot simmered in milk with sugar")
dish("Payasam with Jaggery and Coconut Milk", "pradhaman; ada pradhaman; parippu payasam; moong dal payasam; jaggery payasam; gur ki kheer; gud ki kheer; chana dal payasam", "moong 12, rice 4, jaggery 25, coconut milk 45, cashew 2, ghee 2.3", 150, SWEET, "Moong dal, jaggery and coconut milk with 0.5 tsp ghee per katori")
dish("Sheer Khurma", "sheer korma; sheer kurma; eid seviyan", "vermicelli 9, milk 140, sugar 11, dates 7, almonds 3, cashew 2, pistachio 1, ghee 4.5", 150, SWEET, "Vermicelli in milk with dates, nuts and 1 tsp ghee per katori")
dish("Kada Prasad (Atta Halwa)", "kada prasad; karah prasad; kadah prasad; atta halwa; aate ka halwa; atte ka halwa; wheat halwa", "atta 22, sugar 22, ghee 19", 105, HALWA, "Wheat flour, ghee and sugar in nearly equal parts")
dish("Lauki Halwa (Dudhi Halwa)", "lauki halwa; lauki ka halwa; dudhi halwa; doodhi halwa; beetroot halwa; kaddu ka halwa; kaddu halwa; kashi halwa", "lauki 130, milk 80, khoya 10, sugar 17, ghee 6", 125, HALWA, "Grated bottle gourd cooked in milk with sugar, khoya and a little ghee")
dish("Badam Halwa", "almond halwa; badam ka halwa; kaju halwa", "almonds 33, sugar 32, ghee 20, milk 25", 105, [("small katori", 60), ("tbsp", 20)], "Ground almonds cooked with sugar and ghee")
dish("Sohan Halwa", "multani sohan halwa; habshi halwa; halwa sohan", "maida 20, milk 15, sugar 42, almonds 6, cashew 4, ghee 28", 100, [("piece", 30)], "Hard, brittle halwa of flour, sugar, ghee and nuts")
dish("Bombay Karachi Halwa (Cornflour)", "karachi halwa; bombay halwa; cornflour halwa; muscoth halwa; tirunelveli halwa", "cornflour 17, sugar 55, cashew 4, ghee 13", 105, [("piece", 30)], "Chewy cornflour and sugar halwa with ghee")
dish("Atta Ladoo / Pinni", "atta ladoo; atta laddu; pinni; punjabi pinni; aate ke laddu; methi ladoo; methi ke laddu; alsi ki pinni; alsi ladoo", "atta 40, ghee 26, sugar 28, almonds 5", 99, [("ladoo", 40)], "Roasted wheat flour with ghee, sugar and nuts")
dish("Gond Ladoo", "gond ke laddu; gond laddu; dink ladoo; dinkache ladoo", "atta 28, edible gum 8, ghee 28, jaggery 26, almonds 6, cashew 4", 100, [("ladoo", 35)], "Wheat flour, fried edible gum, jaggery, nuts and ghee")
dish("Rava Ladoo (Suji)", "rava ladoo; rava laddu; suji ladoo; sooji ladoo; suji ke laddu", "suji 42, sugar 32, coconut 6, cashew 2, milk 8, ghee 13", 100, [("ladoo", 35)], "Roasted semolina with sugar, coconut and ghee")
dish("Churma Ladoo", "churma; churma laddu; churma na ladwa; ladwa", "atta 42, ghee 28, jaggery 28", 97, [("ladoo", 50)], "Crushed fried wheat dough with jaggery and ghee")
dish("Til Ladoo (Sesame)", "til ladoo; til laddu; til ke laddu; tilgul; til gul; tilkut; til chikki; ellu urundai", "sesame 48, jaggery 45, peanuts 4, ghee 2", 98, [("ladoo", 20)], "Roasted sesame seeds bound with jaggery")
dish("Gajak / Rewdi", "gajak; gajjak; rewdi; revdi; rewari; til gajak", "sesame 40, jaggery 55, ghee 2", 96, [("piece", 15), ("handful", 30)], "Brittle sesame and jaggery sweet")
dish("Dry Fruit Ladoo (Dates, No Sugar)", "dry fruit ladoo; dates ladoo; khajoor ladoo; khajur ladoo; dry fruit laddu; energy balls; sugar free ladoo; khajoor barfi; anjeer barfi", "dates 55, almonds 15, cashew 12, walnuts 8, sesame 3, ghee 3", 95, [("ladoo", 25)], "Dates and nuts pressed together, no added sugar")
dish("Meethi Boondi", "meethi boondi; sweet boondi; nukti; nukhti; mihidana", "besan 26, sugar 45, oil 13", 98, [("katori", 80), ("tbsp", 12)], "Fried gram flour pearls in sugar syrup")
dish("Panjiri", "panjeeri; atta panjiri; suji panjiri; dhaniya panjiri", "atta 36, ghee 24, sugar 25, almonds 5, makhana 3, dry coconut 3", 96, [("tbsp", 12), ("small katori", 50)], "Wheat flour roasted in ghee with sugar, nuts and fox nuts")
dish("Gol Papdi (Sukhdi)", "sukhdi; gol papdi; gor papdi; gud papdi; gur papdi", "atta 38, ghee 31, jaggery 29", 97, [("piece", 25)], "Wheat flour, ghee and jaggery set in a tray")
dish("Besan Barfi (Mohanthal)", "besan barfi; besan burfi; besan ki barfi; mohanthal; magaj; besan chakki", "besan 35, ghee 27, sugar 32, milk 8", 99, [("piece", 30)], "Gram flour roasted in ghee and set with sugar")
dish("Coconut Barfi", "coconut burfi; nariyal barfi; nariyal ki barfi; kopra pak; khopra pak; narali vadi; thengai burfi", "coconut 52, sugar 34, milk 20, ghee 2", 92, [("piece", 30)], "Fresh coconut and sugar set in a tray")
dish("Kalakand (Milk Cake)", "kalakand; milk cake; alwar milk cake; ajmeri kalakand; doda barfi", "full cream milk 270, sugar 24, ghee 2", 100, [("piece", 35)], "Milk boiled down to grainy solids with sugar")
dish("Cham Cham", "chamcham; chomchom; malai cham cham; khirmohan; kheer mohan", "chhena 42, sugar 32, khoya 6", 100, [("piece", 50)], "Soft cheese rolls in syrup with khoya on top")
dish("Chhena Poda (Baked Cheese Cake)", "chhena poda; chena poda; chenna poda; chhana poda", "chhena 72, sugar 22, suji 4, cashew 2, ghee 3", 90, [("piece", 60)], "Fresh cheese baked with sugar till brown")
dish("Balushahi", "badusha; badushah; balu shahi; makhan bada", "maida 34, ghee 10, oil 10, curd 5, sugar 34", 92, [("piece", 45)], "Fried flour rounds dipped in sugar syrup")
dish("Imarti (Jangri)", "imarti; jangri; amriti; emarti; jaangiri", "urad 26, sugar 45, ghee 14", 103, [("piece", 50)], "Fried urad dal rings in sugar syrup")
dish("Ghevar", "ghewar; malai ghevar; rabdi ghevar; mawa ghevar", "maida 26, ghee 20, sugar 32, full cream milk 20", 90, [("piece", 75)], "Lacy fried flour cake in syrup with a layer of rabdi")
dish("Gujiya (Karanji)", "gujiya; gujia; karanji; kajjikayalu; ghughra; nevri; mawa gujiya; chandrakala", "maida 28, khoya 18, suji 4, sugar 14, dry coconut 3, cashew 3, oil 10", 80, [("gujiya", 45)], "Fried half-moon pastry filled with khoya, coconut and nuts")
dish("Modak", "ukadiche modak; modakam; kozhukattai; kolukattai; kudumulu; undrallu; patoleo", "rice flour 14, coconut 11, jaggery 10, ghee 1", 45, [("modak", 45)], "Rice flour dumpling filled with coconut and jaggery, cooked in steam with a little ghee")
dish("Khaja", "puri khaja; silao khaja; kakinada kaja; madatha kaja; kaja; chiroti", "maida 38, ghee 18, sugar 34", 93, [("piece", 30)], "Layered flour pastry fried and dipped in syrup")
dish("Thekua", "thekuwa; khajuria; gulgule; gulgula; meethe gulgule", "atta 48, jaggery 25, dry coconut 2, ghee 6, oil 9", 90, [("piece", 30)], "Crisp fried biscuit of wheat flour and jaggery")
dish("Adhirasam / Anarsa (Rice and Jaggery)", "adhirasam; athirasam; ariselu; arisa pitha; anarsa; neyyappam; unniyappam; unni appam", "rice flour 42, jaggery 33, sesame 2, oil 12", 92, [("piece", 30)], "Fried rice flour and jaggery cake")
dish("Patishapta (Coconut Pitha)", "patishapta; pitha; pithe; til pitha; puli pithe; dudh puli", "maida 10, rice flour 8, coconut 18, jaggery 13, milk 10, oil 2.3", 65, [("piece", 65)], "Thin pancake rolled around coconut and jaggery, 0.5 tsp oil")
dish("Nankhatai", "naan khatai; nan khatai; khatai; ghee biscuit; butter biscuit; osmania biscuit", "maida 40, besan 5, suji 3, sugar 24, ghee 26", 94, [("piece", 20)], "Crumbly biscuit of flour, sugar and ghee")
dish("Petha (Agra)", "agra petha; petha sweet; kesar petha; angoori petha", "ash gourd 90, sugar 74", 100, [("piece", 25)], "Ash gourd pieces cooked in sugar syrup till clear")
dish("Shahi Tukda (Double ka Meetha)", "shahi tukda; shahi tukra; double ka meetha; bread ka meetha", "bread 32, full cream milk 70, sugar 20, almonds 3, ghee 12", 120, [("plate (2)", 120), ("piece", 60)], "Bread fried in ghee, soaked in syrup and thick milk")
dish("Khubani ka Meetha (Apricot)", "khubani ka meetha; qubani ka meetha; khubani; qubani", "dried apricot 32, sugar 16, cream 12, almonds 2", 100, [("small katori", 100)], "Dried apricots stewed with sugar, served with cream")
dish("Lapsi (Sweet Broken Wheat)", "fada lapsi; meethi lapsi; lapsi sweet; kansar; daliya halwa; dalia halwa", "daliya 26, jaggery 20, raisins 2, almonds 2, ghee 9", 130, HALWA, "Broken wheat cooked with jaggery and 2 tsp ghee per katori")
dish("Aamras", "aam ras; keri no ras; mango pulp; mango puree; aam ka ras", "mango 100, sugar 6, milk 8", 113, [("katori", 150), ("small katori", 100)], "Mango pulp with a little sugar and milk")
dish("Fruit Custard", "custard; custard with fruit; fruit cream; mango custard", "milk 90, cornflour 5, sugar 10, banana 20, apple 20, pomegranate 8", 150, SWEET, "Milk custard with cut fruit")
dish("Falooda", "faluda; kulfi falooda; rose falooda; royal falooda", "milk 110, vermicelli 8, sabja 2, rose syrup 22, ice cream 45", 205, [("glass", 250)], "Milk, rose syrup, vermicelli and basil seeds with a scoop of ice cream")
dish("Cake (Plain Sponge)", "cake; plain cake; sponge cake; vanilla cake; tea cake; fruit cake; plum cake; muffin; cupcake; mawa cake", "maida 28, sugar 25, egg 20, butter 15, milk 12", 92, [("slice", 45), ("muffin", 60)], "Flour, sugar, egg and butter cake without icing")
dish("Cream Pastry", "pastry; cream cake; black forest; black forest cake; birthday cake; pineapple pastry; chocolate pastry; chocolate cake; cream roll", "maida 15, sugar 24, egg 15, butter 6, cream 35, chocolate syrup 8", 100, [("piece", 90)], "Sponge layered with sweet cream")
dish("Chocolate Brownie", "brownie; walnut brownie; fudge brownie", "maida 14, sugar 30, butter 20, egg 18, cocoa 8, walnuts 6", 92, [("piece", 60)], "Dense chocolate cake with butter and walnuts")
dish("Doughnut", "donut; donuts; doughnuts; glazed donut; chocolate donut", "maida 42, sugar 16, milk 15, egg 6, oil 18", 92, [("doughnut", 55)], "Fried sweet dough ring with a sugar glaze")

# --------------------------------------------------------------------------
group("Drinks")
dish("Namkeen Lassi (Salted)", "namkeen lassi; salted lassi; salt lassi; masala lassi; jeera lassi; mint lassi; pudina lassi", "curd 110", 205, GLASS, "Curd whisked with water, salt and roasted cumin")
dish("Fruit Milkshake (Apple / Papaya / Strawberry)", "apple shake; papaya shake; strawberry shake; strawberry milkshake; apple milkshake; papaya milkshake; fruit shake; milkshake", "apple 30, strawberry 25, milk 140, sugar 10", 205, GLASS, "Fruit blended with milk and 2 tsp sugar")
dish("Chikoo Shake", "chiku shake; chikoo milkshake; sapota shake; sapota milkshake", "chikoo 55, milk 140, sugar 8", 203, GLASS, "One chikoo blended with milk and 2 tsp sugar")
dish("Khajoor Shake (Dates, No Sugar)", "khajoor shake; khajur shake; dates shake; dates milkshake; dry fruit shake; anjeer shake; badam shake", "dates 28, milk 165, almonds 3", 195, GLASS, "Dates and almonds blended with milk, no added sugar")
dish("Chocolate Milkshake (with Ice Cream)", "chocolate shake; chocolate milkshake; oreo shake; kitkat shake; thick shake; vanilla shake; oreo milkshake", "milk 140, ice cream 40, chocolate syrup 22", 200, GLASS, "Milk blended with ice cream and chocolate syrup")
dish("Hot Chocolate", "hot cocoa; chocolate milk; cocoa milk", "milk 180, cocoa 5, sugar 12", 195, [("cup", 150), ("mug", 250)], "Hot milk with cocoa and 2.5 tsp sugar")
dish("Bournvita / Horlicks Milk", "bournvita milk; horlicks milk; boost milk; boost; complan; milk with bournvita; milo", "milk 190, bournvita 15", 203, SMALL_GLASS, "Milk with 2 heaped tsp malt powder, no extra sugar")
dish("Ragi Malt (with Milk)", "ragi malt; ragi java; ragi porridge; ragi kanji; ambali; ragi ambali; nachni satva; koozh", "ragi 14, milk 90, jaggery 10", 200, SMALL_GLASS, "Ragi flour cooked in milk and water with jaggery")
dish("Sol Kadhi", "solkadhi; sol kadi; kokum kadhi", "coconut milk 40, garlic 1", 190, SMALL_GLASS, "Thin coconut milk with kokum and garlic")
dish("Kokum / Khus Sharbat (Sweet)", "kokum sharbat; kokum juice; khus sharbat; sharbat; sherbet; squash; orange squash; rasna; tang; nannari sarbath", "sugar 25", 205, SMALL_GLASS, "Fruit or herb syrup in water, 5 tsp sugar per glass")
dish("Bel Sharbat (Wood Apple)", "bel sharbat; bael sharbat; bel ka sharbat; bel juice; wood apple juice", "bel 45, sugar 9", 205, SMALL_GLASS, "Bel pulp in water with 2 tsp sugar")
dish("Gajar Kanji (Fermented)", "gajar kanji; kanji; gajar ki kanji; black carrot kanji; beetroot kanji", "carrot 40, mustard seeds 2", 200, SMALL_GLASS, "Carrots left in salted mustard water to sour, no sugar")
dish("Kashmiri Kahwa", "kahwa; kehwa; qahwa; saffron tea; sulaimani; sulaimani chai", "honey 6, almonds 2", 180, [("cup", 150)], "Green tea with saffron, almonds and 1 tsp honey, no milk")
dish("Lemon Tea (1 tsp Sugar)", "lemon tea; nimbu chai; iced tea; ice tea; black tea with sugar; lebu cha", "sugar 5", 155, [("cup", 150), ("glass", 200)], "Black tea with lemon and 1 tsp sugar, no milk")
raw("Apple Juice", "seb ka juice; fresh apple juice; mixed fruit juice; real juice", (46, 0.1, 11.3, 0.1), SMALL_GLASS, "Pure juice, no added sugar (USDA FDC)")
raw("Pomegranate Juice (Anar)", "anar juice; anar ka juice; pomegranate juice", (54, 0.2, 13.1, 0.3), SMALL_GLASS, "Pure juice, no added sugar (USDA FDC)")
raw("Pineapple Juice", "ananas juice; ananas ka juice", (53, 0.4, 12.9, 0.1), SMALL_GLASS, "Pure juice, no added sugar (USDA FDC)")
raw("Watermelon Juice (Tarbooz)", "watermelon juice; tarbooz juice; tarbuj ka juice", (30, 0.6, 7.6, 0.2), SMALL_GLASS, "Blended watermelon, no added sugar (USDA FDC)")
raw("Carrot Juice (Gajar)", "carrot juice; gajar juice; gajar ka juice; abc juice; beetroot juice; carrot beetroot juice; vegetable juice", (40, 1.0, 9.3, 0.2), SMALL_GLASS, "Pure carrot juice, close to carrot and beetroot juice (USDA FDC)")

# --------------------------------------------------------------------------
group("Fruit and dry fruit")
raw("Avocado", "butter fruit; makhanphal; guacamole", (160, 2.0, 8.5, 14.7), [("half", 75), ("medium", 150)], "Flesh only (USDA FDC)")
raw("Dragon Fruit", "pitaya; kamalam; dragonfruit", (57, 0.4, 15.2, 0.1), [("half", 100), ("medium", 200), ("katori", 120)], "Flesh only (USDA FDC)")
raw("Cherries", "cherry; red cherry", (63, 1.1, 16.0, 0.2), [("katori", 120), ("piece", 8)], "Without stones (USDA FDC)")
raw("Blueberries", "blueberry", (57, 0.7, 14.5, 0.3), [("katori", 120), ("handful", 40)], "Fresh or frozen, unsweetened (USDA FDC)")
raw("Peach (Aadoo)", "peach; aadoo; aadu; adoo", (39, 0.9, 9.5, 0.3), [("medium", 150)], "Without the stone (USDA FDC)")
raw("Ripe Jackfruit (Kathal)", "ripe jackfruit; pakka kathal; chakka; phanas; jackfruit", (95, 1.7, 23.3, 0.6), [("piece", 20), ("katori", 120)], "Yellow ripe pods without seeds (USDA FDC)")
raw("Mulberry (Shahtoot)", "mulberry; shahtoot; shahtut", (43, 1.4, 9.8, 0.4), [("katori", 120), ("handful", 40)], "Fresh (USDA FDC)")
raw("Fresh Fig (Anjeer)", "fresh fig; fresh anjeer; figs", (74, 0.8, 19.2, 0.3), [("piece", 50)], "Fresh (USDA FDC)")
raw("Dried Fig (Anjeer)", "anjeer; dried fig; dry anjeer; dried figs; sukha anjeer", (249, 3.3, 63.9, 0.9), [("piece", 15)], "Dried (USDA FDC)")
raw("Dried Apricot (Khubani)", "dried apricot; dry apricot; jardalu; dried apricots; khurmani", (241, 3.4, 62.6, 0.5), [("piece", 8), ("handful", 30)], "Dried, without stones (USDA FDC)")
raw("Amla (Indian Gooseberry)", "amla; awla; aamla; gooseberry; nellikai", (44, 0.9, 10.2, 0.6), [("piece", 35)], "Fresh, without the stone (USDA FDC)")
raw("Ber (Indian Jujube)", "ber; jujube; bor; indian plum", (79, 1.2, 20.2, 0.2), [("piece", 15), ("katori", 120)], "Fresh, without the stone (USDA FDC)")
raw("Star Fruit (Kamrakh)", "star fruit; kamrakh; starfruit; carambola", (31, 1.0, 6.7, 0.3), [("medium", 90)], "Fresh (USDA FDC)")
raw("Dry Coconut (Copra)", "dry coconut; sukha nariyal; khopra; copra; desiccated coconut; kobbari", (660, 6.9, 23.7, 64.5), [("tbsp", 7), ("piece", 20)], "Dried, unsweetened (USDA FDC)")
raw("Melon Seeds (Magaz)", "magaz; melon seeds; char magaz; kharbooja seeds; watermelon seeds", (557, 28.3, 15.3, 47.4), [("tbsp", 9), ("handful", 28)], "Dried, shelled (USDA FDC)")


# --------------------------------------------------------------------------
_TSP = re.compile(r"(\d+(?:\.\d+)?) (tsp|tbsp) (?:raw )?(?:mustard |coconut )?(?:oil|ghee|butter)\b")
_PER = re.compile(r"\bper (plate|katori|bowl|slice|glass)\b")
# The same as _namesFat in lib/services/oil.dart.
_NAMES_FAT = re.compile(r"\b(oil|ghee|(?<!peanut )butter|tadka|fried)\b")


def ingredients(recipe: str) -> list[tuple[str, float]]:
    out = []
    for part in recipe.split(","):
        name, grams = part.strip().rsplit(" ", 1)
        out.append((name, float(grams)))
    return out


def work_out(d: Dish, catalogue: dict[int, tuple[float, float, float, float]]) -> tuple[float, float, float, float]:
    """The dish's kcal, protein, carbs and fat per 100 g cooked."""
    total = [0.0, 0.0, 0.0, 0.0]
    for name, grams in ingredients(d.recipe):
        if name.startswith("#"):
            values = catalogue[int(name[1:])]
        elif name in FROM_CATALOGUE:
            values = catalogue[FROM_CATALOGUE[name]]
        else:
            values = OTHERS[name]
        for i in range(4):
            total[i] += values[i] * grams / 100
    kcal, protein, carbs, fat = (round(t / d.cooked * 100, 1) for t in total)
    return float(round(kcal)), protein, carbs, fat


def check(d: Dish | Raw, per_100g: tuple[float, float, float, float]) -> list[str]:
    """What's wrong with a row, if anything."""
    wrong = []
    kcal, protein, carbs, fat = per_100g
    if not 1 <= len(d.name) <= 200:
        wrong.append("name length")
    if len(d.aliases) > 20:
        wrong.append(f"{len(d.aliases)} aliases")
    if len(d.how) > 300:
        wrong.append("the note is too long")
    if protein + carbs + fat > 100:
        wrong.append("macros over 100 g")
    energy = 4 * protein + 4 * carbs + 9 * fat
    if abs(energy - kcal) > max(8, kcal * 0.2):
        wrong.append(f"energy {kcal} but the macros give {energy:.0f}")
    if isinstance(d, Dish):
        items = ingredients(d.recipe)
        if d.cooked > 0 and sum(g for _, g in items) < d.cooked * 0.03:
            wrong.append("too little goes in")
        said = [(float(n) * (4.5 if u == "tsp" else 13.5)) for n, u in _TSP.findall(d.how)]
        if said and "#" not in d.recipe:
            per = _PER.search(d.how)
            sizes_ = dict(d.portions)
            grams = next((g for u, g in d.portions if per and u.startswith(per.group(1))), d.portions[0][1])
            fat_in = sum(g for n, g in items if n in ("oil", "ghee", "butter")) * grams / d.cooked
            if abs(sum(said) - fat_in) > 1.2:
                wrong.append(f"says {sum(said):.1f} g fat, recipe has {fat_in:.1f} g in {grams} g ({sizes_})")
        # The app asks how much oil a dish had only when its note names some.
        added = sum(g for n, g in items if n in ("oil", "ghee", "butter")) / d.cooked * 100
        if d.group in COOKED_IN_OIL and added > 1 and not _NAMES_FAT.search(d.how.lower()):
            wrong.append(f"{added:.1f} g of oil in 100 g, and the note doesn't say so")
    return wrong


def rows(catalogue: dict[int, tuple[float, float, float, float]]) -> list[tuple]:
    """Each food as the generator's tuple."""
    out = []
    for d in ALL:
        per = d.per_100g if isinstance(d, Raw) else work_out(d, catalogue)
        problems = check(d, per)
        assert not problems, f"{d.name}: {problems}"
        portions = [{"unit": u, "grams": g} for u, g in d.portions]
        source = "usda_fdc" if isinstance(d, Raw) else "recipe"
        out.append((d.name, d.aliases, *per, portions, d.how, source))
    return out


if __name__ == "__main__":
    import json
    import sys
    from pathlib import Path

    sys.stdout.reconfigure(encoding="utf-8")  # type: ignore[union-attr]
    foods = json.loads((Path(__file__).resolve().parents[1] / "assets" / "foods.json").read_text(encoding="utf-8"))
    known = {
        int(f["id"][-12:], 16): (f["kcal_per_100g"], f["protein_g_per_100g"], f["carbs_g_per_100g"], f["fat_g_per_100g"])
        for f in foods
    }
    section = ""
    for d in ALL:
        if d.group != section:
            section = d.group
            print(f"\n== {section}")
        per = d.per_100g if isinstance(d, Raw) else work_out(d, known)
        unit, grams = d.portions[0]
        one = [round(v * grams / 100) for v in per]
        print(f"{d.name} | {per[0]:.0f} /100 g | {unit} {grams} g = {one[0]} kcal, P{one[1]} C{one[2]} F{one[3]}" + "".join(f"  !! {w}" for w in check(d, per)))
    print(f"\n{len(ALL)} foods")
