import 'package:aurafit/widgets/aura_icon.dart';

/// The icon for a dish or a food, from the last word of its name that says
/// what kind of thing it is: a masala dosa is a dosa, and a plate of kachori
/// sabzi is mostly sabzi. What's in brackets or comes after "with" doesn't
/// count: a fish curry in coconut milk is no drink. When no word says it, it
/// goes by the [unit] it's served in.
AuraIcons foodIcon(String name, {String? unit}) {
  final lower = name.toLowerCase();
  if (_powder.hasMatch(lower)) return AuraIcons.bolt;
  final end = lower.indexOf(_details);
  final main = end > 0 ? lower.substring(0, end) : lower;
  if (_egg.hasMatch(main) && !_noEgg.hasMatch(main)) return AuraIcons.egg;
  AuraIcons? icon;
  var last = (end: 0, length: 0);
  for (final MapEntry(key: kind, value: words) in _kinds.entries) {
    for (final match in words.allMatches(main)) {
      final here = (end: match.end, length: match.end - match.start);
      // At the same spot, more words say more: gulab jamun is no jamun.
      if (here.end > last.end ||
          here.end == last.end && here.length > last.length) {
        last = here;
        icon = kind;
      }
    }
  }
  return icon ??
      switch (unit) {
        'katori' || 'small katori' || 'bowl' => AuraIcons.bowl,
        'glass' || 'small glass' => AuraIcons.cup,
        _ => AuraIcons.food,
      };
}

final _egg = RegExp(r'\beggs?\b|omelette|\banda\b|\bbhurji\b');
final _noEgg = RegExp('paneer|tofu|eggless');

final _powder = RegExp(
  'whey|creatine|protein (bar|powder|chips|ultimate)|max protein|mass gainer',
);
final _details = RegExp(r' \(| with ');

RegExp _anyOf(List<String> words) {
  // The longest first, or "horlicks" is found where it says "horlicks milk".
  final all = [...words]..sort((a, b) => b.length.compareTo(a.length));
  return RegExp('\\b(?:${all.join('|')})s?\\b');
}

final _kinds = {
  AuraIcons.food: _anyOf(const ['kebab', 'kabab', 'tikka']),
  AuraIcons.mug: _anyOf(const [
    'coffee', 'chai', 'tea', 'horlicks', 'horlicks milk', 'bournvita', //
    'bournvita milk', 'doodh', 'kahwa', 'hot chocolate', //
  ]),
  AuraIcons.cup: _anyOf(const [
    'milk', 'juice', 'shake', 'milkshake', 'smoothie', 'lassi', 'drink', //
    'water', 'sharbat', 'buttermilk', 'chaas', 'cola', 'panna', 'thandai', //
    'jaljeera', 'nimbu pani', 'malt', 'kanji', 'sol kadhi', 'falooda', //
  ]),
  AuraIcons.apple: _anyOf(const [
    'apple', 'banana', 'papaya', 'mango', 'guava', 'orange', 'mosambi', //
    'watermelon', 'muskmelon', 'grape', 'pineapple', 'pear', 'strawberry', //
    'kiwi', 'litchi', 'plum', 'jamun', 'pomegranate', 'sapodilla', 'date', //
    'raisin', 'avocado', 'fruit', 'cherrie', 'blueberrie', 'peach', //
    'jackfruit', 'mulberry', 'fig', 'apricot', 'amla', 'ber', 'lemon', //
    'coconut', //
  ]),
  AuraIcons.cookie: _anyOf(const [
    // Sweets.
    'biscuit', 'cookie', 'ladoo', 'pinni', 'gulab jamun', 'barfi', 'burfi', //
    'halwa', 'chocolate', 'jalebi', 'rasgulla', 'rasmalai', 'katli', 'peda', //
    'kalakand',
    'sandesh',
    'chikki',
    'ice cream',
    'kulfi',
    'jaggery',
    'sugar',
    'honey', //
    'cake', 'pastry', 'brownie', 'doughnut', 'gajak', 'rewdi', 'boondi', //
    'panjiri', 'papdi', 'cham cham', 'balushahi', 'imarti', 'ghevar', //
    'gujiya', 'modak', 'khaja', 'thekua', 'patishapta', 'nankhatai', //
    'petha', 'tukda', 'murabba', 'anarsa', 'prasad', 'poda', 'malpua', //
    'shakarpara', 'jam', //
    // Snacks.
    'chip',
    'masala munch',
    'namkeen',
    'mixture',
    'bhujia',
    'sev',
    'kurkure',
    'fafda', //
    'almond', 'walnut', 'cashew', 'pistachio', 'peanut', 'makhana', //
    'fox nut', 'seed', 'samosa', 'pakora', 'pakoda', //
    'vada', 'bonda', 'tikki', 'cutlet', 'mathri', 'chakli', 'murukku', //
    'kachori', 'popcorn', 'papad', 'rusk', 'dhokla', 'khandvi', 'handvo', //
    'patra', 'vadi', 'muthiya', 'khamani', 'bhakarwadi', 'puff', 'fries', //
    'nugget', 'fish finger', 'golgappa', 'pani puri', 'bhel puri', //
    'sev puri', 'dahi puri', 'crispy corn', 'litti', //
  ]),
  AuraIcons.toast: _anyOf(const [
    'roti', 'phulka', 'chapati', 'paratha', 'parotta', 'naan', 'kulcha', //
    'puri', 'poori', 'bhatura', 'bread', 'toast', 'sandwich', 'dosa', //
    'idli', 'uttapam', 'chilla', 'adai', 'pesarattu', 'burger', 'pizza', //
    'pav', 'bun', 'roll', 'frankie', 'wrap', 'shawarma', 'thepla', //
    'khakhra', 'poli', 'baati', 'bhakri', 'appam', 'thalipeeth', 'koki', //
    'sheermal', 'puttu', 'idiyappam', 'cheese', 'cheese slice', 'dabeli', //
  ]),
  AuraIcons.bowl: _anyOf(const [
    'dal', 'soup', 'rasam', 'curry', 'sambar', 'rajma', 'chole', 'chana', //
    'chickpea', 'sabzi', 'saag', 'bhaji', 'khichdi', 'rice', 'chawal', //
    'pulao', 'biryani', 'mandi', 'poha', 'upma', 'oat', 'curd', 'dahi', //
    'yogurt',
    'skyr',
    'raita',
    'kheer',
    'payasam',
    'phirni',
    'rabdi',
    'basundi', //
    'custard', 'shrikhand', 'khurma', 'lapsi', 'aamras', 'meetha', 'pasta', //
    'noodle', 'maggi', 'chopsuey', 'manchurian', 'kadhi', 'gravy', //
    'masala', 'korma', 'kurma', 'kofta', 'kofte', 'salad', 'chaat', //
    'pattice', 'muesli', 'flake', 'daliya', 'pongal', 'bath', 'bhaat', //
    'keema', 'usal', 'misal', 'misal pav', 'lentil', 'bean', 'porridge', //
    'chutney',
    'pickle',
    'idli podi',
    'lemon chicken',
    'launji',
    'makhani',
    'stew',
    'jalfrezi',
    'handi',
    'bhurji', //
    'tofu bhurji', 'paneer bhurji', 'bharta', 'chokha', 'sprout', //
    'jackfruit biryani', 'banana flower', 'raw banana', 'stir-fry', //
  ]),
};
