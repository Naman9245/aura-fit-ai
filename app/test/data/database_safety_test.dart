import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the database file uses write-ahead logging', () async {
    final dir = await Directory.systemTemp.createTemp('aurafit_wal');
    addTearDown(() => dir.delete(recursive: true));
    final db = AppDatabase(NativeDatabase(File('${dir.path}/aurafit.sqlite')));
    addTearDown(db.close);

    final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
    expect(mode.data.values.single, 'wal');
    final sync = await db.customSelect('PRAGMA synchronous').getSingle();
    // 1 is NORMAL.
    expect(sync.data.values.single, 1);
  });
}
