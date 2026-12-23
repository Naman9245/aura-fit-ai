import 'package:aurafit/widgets/aura_icon.dart';

/// The icon for a dish or a food, from its name.
AuraIcons foodIcon(String name) {
  final words = name.toLowerCase();
  bool has(String pattern) => RegExp(pattern).hasMatch(words);
  if (has(r'\begg|omelette|bhurji|anda\b') && !has('eggplant|eggless')) {
    return AuraIcons.egg;
  }
  if (has('whey|creatine|protein (bar|powder|chips)|max protein|mass gainer')) {
    return AuraIcons.bolt;
  }
  if (has(r'coffee|\bchai\b|\btea\b|horlicks|bournvita|turmeric milk|doodh')) {
    return AuraIcons.mug;
  }
  if (has(
    r'\bmilk\b|juice|shake|smoothie|lassi|drink|water|sharbat|buttermilk|'
    r'chaas|cola|panna|thandai|jaljeera|nimbu pani',
  )) {
    return AuraIcons.cup;
  }
  if (has(
    r'\bapple|banana|papaya|mango\b|guava|orange|melon|grapes|pineapple|'
    r'\bpear\b|strawberry|kiwi|litchi|plum|jamun\)?$|pomegranate|chikoo|'
    r'sitaphal|dates|raisin',
  )) {
    return AuraIcons.apple;
  }
  if (has(
    'biscuit|cookie|ladoo|jamun|barfi|burfi|halwa|chocolate|jalebi|'
    'rasgulla|rasmalai|katli|peda|sandesh|chikki|chips|namkeen|bhujia|'
    'kurkure|almond|walnut|cashew|pista|peanut|makhana|seeds|samosa|pakora|'
    'pakoda|vada|tikki|mathri|chakli|kachori|popcorn|papad|rusk|ice cream|'
    'kulfi|jaggery|sugar|honey|dhokla',
  )) {
    return AuraIcons.cookie;
  }
  if (has(
    'roti|phulka|chapati|paratha|naan|kulcha|puri|poori|bhatura|bread|toast|'
    'sandwich|dosa|idli|uttapam|chilla|burger|pizza|pav|roll|thepla|khakhra|'
    'poli|baati|litti|bhakri|appam|wrap|cheese',
  )) {
    return AuraIcons.toast;
  }
  if (has(
    'dal|soup|rasam|curry|sambar|rajma|chole|chana|sabzi|khichdi|rice|'
    'pulao|biryani|poha|upma|oats|curd|dahi|yogurt|raita|kheer|pasta|'
    'noodle|maggi|kadhi|gravy|masala|korma|kofta|salad|chaat|muesli|flakes|'
    'daliya|pongal|bath|keema|saag|usal|lentil|bean|porridge|chutney|makhani',
  )) {
    return AuraIcons.bowl;
  }
  return AuraIcons.food;
}
