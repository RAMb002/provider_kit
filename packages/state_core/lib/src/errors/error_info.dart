/// {@template state_core.error_info}
/// Structured information associated with an error.
///
/// [ErrorInfo] provides a consistent representation of error information
/// that can be used by application logic or presentation layers.
///
/// [message] contains a descriptive message or an application-defined
/// localization key. Its interpretation and resolution are left to the
/// consuming application.
///
/// [code] optionally provides a machine-readable identifier that can be
/// used to distinguish error types or determine application-specific
/// error handling.
///
/// ### Example
///
/// ```dart
/// const ErrorInfo(
///   message: 'The email or password is incorrect.',
///   code: 'invalid_credentials',
/// );
/// ```
/// {@endtemplate}
final class ErrorInfo {
  /// {@macro state_core.error_info}
  const ErrorInfo({required this.message, this.code});

  /// {@template state_core.error_info.message}
  /// The message associated with the error.
  ///
  /// It may contain descriptive text or an application-defined
  /// localization key. This package does not interpret or resolve it.
  /// {@endtemplate}
  final String message;

  /// {@template state_core.error_info.code}
  /// An optional machine-readable identifier for the error.
  /// {@endtemplate}
  final String? code;

  @override
  bool operator ==(Object other) {
    return other is ErrorInfo && other.message == message && other.code == code;
  }

  @override
  int get hashCode => Object.hash(message, code);

  @override
  String toString() {
    return 'ErrorInfo(message: $message, code: $code)';
  }
}
