import 'package:meta/meta.dart';
import 'package:mutations/mutations.dart';

/// The settings applied by `ChangeNotifierKit.configure`.
@internal
abstract final class KitSettings {
  static bool isConfigured = false;

  static StateObserver? observer;

  static ErrorInfoMapper? errorInfoMapper;

  static MutationConcurrency mutationConcurrency = MutationConcurrency.parallel;

  static void reset() {
    isConfigured = false;
    observer = null;
    errorInfoMapper = null;
    mutationConcurrency = MutationConcurrency.parallel;
  }
}
