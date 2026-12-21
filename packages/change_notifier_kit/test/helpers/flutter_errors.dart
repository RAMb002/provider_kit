import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Collects the errors reported to [FlutterError.onError] until the test ends.
List<FlutterErrorDetails> captureFlutterErrors() {
  final List<FlutterErrorDetails> errors = <FlutterErrorDetails>[];
  final FlutterExceptionHandler? previous = FlutterError.onError;

  FlutterError.onError = errors.add;
  addTearDown(() => FlutterError.onError = previous);

  return errors;
}
