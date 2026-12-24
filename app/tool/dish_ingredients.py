"""What each ingredient holds, per 100 g raw: kcal, protein, carbs, fat.

The dishes in dish_recipes.py are worked out from these. An ingredient that
is also a food in the catalogue (a number) uses that food's own figures, so
the two can't drift apart. The rest are from USDA FoodData Central, and for
Indian vegetables USDA doesn't have, from India's National Institute of
Nutrition food tables.
"""

from __future__ import annotations

# Name used in a recipe -> the number of the food in the catalogue.
FROM_CATALOGUE: dict[str, int] = {
    "atta": 1, "maida": 2, "suji": 3, "besan": 4, "ragi": 5, "bajra": 7,
    "makki": 8, "rice flour": 9, "rice": 10, "poha": 15, "murmura": 16,
    "sabudana": 17, "daliya": 18, "sattu": 20, "vermicelli": 21, "samak": 23,
    "kuttu": 24, "toor": 25, "moong": 26, "whole moong": 27, "masoor": 29,
    "whole masoor": 30, "urad": 31, "whole urad": 32, "chana dal": 33,
    "chickpeas": 34, "kala chana": 35, "rajma": 36, "lobia": 37,
    "soybean": 39, "peas": 40, "paneer": 41, "tofu": 43, "milk": 44,
    "curd": 47, "hung curd": 49, "egg": 51, "yolk": 53, "chicken breast": 54,
    "chicken thigh": 55, "goat lean": 56, "rohu": 57, "surmai": 58,
    "prawn": 60, "ghee": 61, "oil": 62, "potato": 63, "sweet potato": 64,
    "onion": 65, "tomato": 66, "cucumber": 67, "carrot": 68, "beetroot": 69,
    "radish": 70, "spinach": 71, "methi": 72, "cauliflower": 73,
    "cabbage": 74, "broccoli": 75, "okra": 76, "brinjal": 77, "lauki": 78,
    "turai": 79, "karela": 80, "capsicum": 81, "beans": 82, "mushroom": 83,
    "corn": 84, "pumpkin": 85, "drumstick": 86, "plantain": 87, "banana": 89,
    "apple": 90, "papaya": 91, "mango": 92, "guava": 93, "pomegranate": 94,
    "watermelon": 96, "chikoo": 99, "pineapple": 100, "dates": 102,
    "raisins": 103, "almonds": 104, "walnuts": 105, "cashew": 106,
    "pistachio": 107, "peanuts": 108, "roasted chana": 109, "makhana": 110,
    "sesame": 115, "coconut": 116, "sugar": 117, "jaggery": 118, "honey": 119,
    "cocoa": 120, "full cream milk": 328, "cheese": 338, "butter": 339,
    "soya chunks": 359, "bread": 383, "pav": 384, "papad": 385, "sev": 395,
    "bournvita": 405, "mayonnaise": 406, "noodles": 387, "ice cream": 471,
    "strawberry": 483, "cream": 489, "khoya": 490,
}

# Everything else: (kcal, protein, carbs, fat) per 100 g.
OTHERS: dict[str, tuple[float, float, float, float]] = {
    # Vegetables
    "yam": (84, 2.0, 18.4, 0.1),
    "ivy gourd": (21, 1.4, 3.6, 0.2),
    "cluster beans": (35, 3.2, 7.5, 0.4),
    "flat beans": (46, 3.2, 8.3, 0.3),
    "pointed gourd": (22, 1.8, 3.8, 0.3),
    "snake gourd": (18, 0.6, 3.6, 0.3),
    "spiny gourd": (28, 1.8, 5.6, 0.4),
    "ash gourd": (13, 0.4, 3.0, 0.2),
    "turnip": (28, 0.9, 6.4, 0.1),
    "lotus stem": (74, 2.6, 17.2, 0.1),
    "raw jackfruit": (51, 2.6, 9.4, 0.3),
    "raw papaya": (27, 0.7, 5.7, 0.2),
    "amaranth": (23, 2.5, 4.0, 0.3),
    "bathua": (43, 4.2, 7.3, 0.8),
    "mustard leaves": (27, 2.9, 4.7, 0.4),
    "dill": (43, 3.5, 7.0, 1.1),
    "gongura": (45, 1.9, 8.0, 0.8),
    "gram leaves": (97, 7.0, 14.1, 1.4),
    "taro": (112, 1.5, 26.5, 0.2),
    "taro leaves": (42, 5.0, 6.7, 0.7),
    "banana flower": (34, 1.7, 5.1, 0.7),
    "coriander": (23, 2.1, 3.7, 0.5),
    "garlic": (149, 6.4, 33.1, 0.5),
    "ginger": (80, 1.8, 17.8, 0.8),
    "green chilli": (40, 2.0, 9.5, 0.2),
    "tamarind": (239, 2.8, 62.5, 0.6),
    "raw mango": (44, 0.7, 10.1, 0.1),
    "amla": (44, 0.9, 10.2, 0.6),
    "bel": (137, 1.8, 31.8, 0.3),
    # Grains, pulses and starches
    "cornflour": (381, 0.3, 91.3, 0.1),
    "breadcrumbs": (395, 13.4, 72.0, 5.3),
    "horse gram": (321, 22.0, 57.2, 0.5),
    "split peas": (352, 23.8, 63.7, 1.2),
    "val": (347, 24.9, 60.1, 0.8),
    "amaranth flour": (371, 13.6, 65.3, 7.0),
    "moong wadi": (350, 23.5, 60.0, 2.0),
    "urad wadi": (350, 23.0, 58.0, 3.0),
    "dried sangri": (300, 17.0, 55.0, 2.0),
    "soya chaap": (269, 18.0, 35.5, 6.9),  # frozen, two brands' labels
    # Dairy, sugar, nuts and seeds
    "chhena": (265, 18.3, 1.2, 20.8),
    "coconut milk": (197, 2.0, 2.8, 21.3),
    "dry coconut": (660, 6.9, 23.7, 64.5),
    "poppy seeds": (525, 18.0, 28.1, 41.6),
    "mustard seeds": (508, 26.1, 28.1, 36.2),
    "methi seeds": (323, 23.0, 58.4, 6.4),
    "edible gum": (330, 1.0, 82.0, 0.3),
    "dried apricot": (241, 3.4, 62.6, 0.5),
    "rose syrup": (310, 0.0, 77.0, 0.0),
    "chocolate syrup": (279, 2.1, 65.1, 1.1),
    "sabja": (442, 15.0, 45.0, 17.0),
    # Meat, fish and eggs. "Chicken" is a home curry cut without bones, half
    # breast and half leg. "Mutton" is a goat curry cut with its usual fat.
    "chicken": (120, 21.1, 0.0, 3.4),
    "mutton": (155, 20.0, 0.0, 8.0),
    "mutton mince": (185, 18.7, 0.0, 12.0),
    "liver": (130, 19.0, 2.5, 4.0),
    "goat brain": (122, 10.4, 0.0, 8.6),
    "trotters": (212, 21.0, 0.0, 13.5),
    "pork": (186, 17.4, 0.0, 12.4),
    "duck": (135, 18.3, 0.0, 6.0),
    "hilsa": (240, 20.5, 0.0, 17.5),
    "mackerel": (139, 19.5, 0.0, 6.5),
    "sardine": (150, 19.5, 0.0, 8.0),
    "bombay duck": (62, 13.0, 0.0, 1.0),
    "crab": (87, 18.1, 0.0, 1.1),
    "squid": (92, 15.6, 3.1, 1.4),
    # Spice powders and sauces
    "masala": (300, 11.0, 55.0, 12.0),
    "chilli sauce": (110, 1.5, 24.0, 0.8),
    "soy sauce": (60, 8.0, 5.6, 0.1),
    "schezwan sauce": (200, 2.5, 17.0, 13.5),
}
