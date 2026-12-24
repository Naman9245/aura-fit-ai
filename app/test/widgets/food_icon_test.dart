import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/food_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectIcons(AuraIcons icon, List<String> names, {String? unit}) {
    for (final name in names) {
      expect(foodIcon(name, unit: unit), icon, reason: name);
    }
  }

  test('the last word that says what a dish is decides its picture', () {
    expectIcons(AuraIcons.toast, [
      'Masala Dosa',
      'Dal Paratha',
      'Vada Pav',
      'Peanut Butter Banana Toast',
      'Paneer Tikka / Bhurji Sandwich',
      'Veg Burger (Aloo Tikki)',
    ]);
    expectIcons(AuraIcons.bowl, [
      'Kachori Sabzi (Plate)',
      'Makhana Kheer',
      'Kache Kele ke Kofte (Raw Banana Kofta)',
      'Paneer Bhurji',
      'Veg Kolhapuri with Gravy',
    ], unit: 'katori');
    expectIcons(AuraIcons.cookie, [
      'Masala Papad',
      'Dry Fruit Ladoo (Dates, No Sugar)',
      'Gulab Jamun',
      'Dark Chocolate (70% Cocoa, Amul Dark)',
      'Pani Puri / Golgappa',
      'Milk Barfi / Khoya Burfi',
      'Kalakand (Milk Cake)',
    ]);
    expectIcons(AuraIcons.apple, ['Jamun', 'Watermelon (Tarbooz)']);
  });

  test('what’s in brackets or comes after "with" is only a detail', () {
    expectIcons(AuraIcons.bowl, [
      'Prawn Curry (Coconut Milk)',
      'Payasam with Jaggery and Coconut Milk',
      'Meen Moilee (Fish in Coconut Milk)',
    ], unit: 'katori');
    expectIcons(AuraIcons.toast, ['Kothu Parotta (with Egg)']);
    expectIcons(AuraIcons.cup, ['Ragi Malt (with Milk)', 'Badam Milk']);
    expectIcons(AuraIcons.mug, [
      'Masala Chai (Home Milk Tea, 1 tsp Sugar)',
      'Bournvita / Horlicks Milk',
      'Hot Chocolate',
    ]);
  });

  test('an egg only for eggs', () {
    expectIcons(AuraIcons.egg, [
      'Boiled Egg',
      'Egg Curry',
      'Egg Biryani (Anda Biryani)',
      'Bread Omelette',
      'Omelette: 2 eggs, masala, in 1 tsp oil',
    ]);
    expect(foodIcon('Paneer Pasanda', unit: 'katori'), AuraIcons.bowl);
    expect(foodIcon('Eggplant / Brinjal (Baingan, Raw)'), AuraIcons.food);
  });

  test('without a word that tells, it goes by how it’s served', () {
    expect(foodIcon('Aloo Gobhi (Dry)', unit: 'katori'), AuraIcons.bowl);
    expect(foodIcon('Shikanji', unit: 'glass'), AuraIcons.cup);
    expect(foodIcon('Mutton Chops', unit: 'chop'), AuraIcons.food);
    expect(foodIcon('Mutton Chops'), AuraIcons.food);
  });
}
