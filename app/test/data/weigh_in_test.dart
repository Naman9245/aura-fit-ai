import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

// A day has one weigh-in, however quickly it's saved, removed and brought
// back.
void main() {
  final day = DateTime(2026, 12, 23);
  late AppDatabase db;
  late LogRepository log;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    log = LogRepository(db);
  });
  tearDown(() => db.close());

  Future<double?> weight() async => (await log.getDay(day)).weightLog?.weightKg;

  test('Undo brings a removed one back', () async {
    await log.saveWeightForDay(day: day, weightKg: 64);
    final removed = await log.deleteWeightLog(
      (await log.getDay(day)).weightLog!,
    );
    expect(await weight(), isNull);
    await removed.undo();
    expect(await weight(), 64);
  });

  test('a new one saved before the Undo is the one that stays', () async {
    await log.saveWeightForDay(day: day, weightKg: 64);
    final removed = await log.deleteWeightLog(
      (await log.getDay(day)).weightLog!,
    );
    await Future.wait([
      log.saveWeightForDay(day: day, weightKg: 63.5),
      removed.undo(),
    ]);
    expect(await weight(), 63.5);
  });

  test('two saves at once make one, the last', () async {
    await Future.wait([
      log.saveWeightForDay(day: day, weightKg: 64),
      log.saveWeightForDay(day: day, weightKg: 63.8),
    ]);
    expect(await weight(), 63.8);
  });
}
