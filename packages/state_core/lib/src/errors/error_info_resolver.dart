import 'dart:async';

import 'package:state_core/src/errors/error_info.dart';
import 'package:state_core/src/errors/error_info_mapper.dart';

/// The fallback [ErrorInfoMapper].
///
/// Uses the error's string representation as [ErrorInfo.message].
ErrorInfo defaultErrorInfoMapper(Object error, StackTrace stackTrace) {
  return ErrorInfo(message: error.toString());
}

/// Converts [error] into an [ErrorInfo] using [mapper].
///
/// When [mapper] is `null`, [defaultErrorInfoMapper] is used.
///
/// A failing [mapper] never interrupts error handling: its failure is
/// reported to the current [Zone] as an uncaught error, and
/// [defaultErrorInfoMapper] is used for [error] instead.
ErrorInfo resolveErrorInfo(
  Object error,
  StackTrace stackTrace, {
  ErrorInfoMapper? mapper,
}) {
  if (mapper == null) return defaultErrorInfoMapper(error, stackTrace);

  try {
    return mapper(error, stackTrace);
  } catch (mapperError, mapperStackTrace) {
    Zone.current.handleUncaughtError(mapperError, mapperStackTrace);
    return defaultErrorInfoMapper(error, stackTrace);
  }
}
