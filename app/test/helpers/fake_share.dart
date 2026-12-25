import 'package:aurafit/services/data_export.dart';

/// The phone's share sheet, keeping what it was given.
class FakeShare implements ShareService {
  /// The files made for sharing that are still on the phone.
  List<ExportedFile> files = const [];

  /// How many times the diary's own file was copied.
  var copies = 0;

  /// How many times everything was cleared.
  var cleared = 0;

  /// Runs before each call, to fail or to look at something.
  Future<void> Function()? before;

  @override
  Future<void> shareFiles(List<ExportedFile> files) async {
    await before?.call();
    this.files = files;
  }

  @override
  Future<void> shareDiary() async {
    await before?.call();
    copies++;
  }

  @override
  Future<void> clear() async {
    await before?.call();
    cleared++;
    files = const [];
  }
}
