import 'package:flutter/widgets.dart';
import 'package:state_widgets/state_widgets.dart';

/// Provides a locale that tests can change.
class TestLocale extends InheritedWidget {
  /// Provides [locale] to [child].
  const TestLocale({super.key, required this.locale, required super.child});

  /// The current locale.
  final String locale;

  /// The locale above [context], which [context] then depends on.
  static String of(BuildContext context) {
    final TestLocale? scope = context
        .dependOnInheritedWidgetOfExactType<TestLocale>();

    assert(scope != null, 'No TestLocale found in context.');

    return scope!.locale;
  }

  @override
  bool updateShouldNotify(TestLocale oldWidget) => locale != oldWidget.locale;
}

/// Resolves every message to `'<locale>:<message>'`, with the locale of
/// [TestLocale].
String? testLocaleMessageResolver(BuildContext context, String message) {
  return '${TestLocale.of(context)}:$message';
}

/// Default builders that show an empty box.
Widget testDefaultInitialBuilder(BuildContext context, bool isSliver) {
  return const SizedBox();
}

/// Default builders that show an empty box.
Widget testDefaultLoadingBuilder(
  BuildContext context,
  LoadingStateDetails details,
  bool isSliver,
) {
  return const SizedBox();
}

/// Default builders that show an empty box.
Widget testDefaultErrorBuilder(
  BuildContext context,
  ErrorStateDetails details,
  bool isSliver,
) {
  return const SizedBox();
}

/// Default builders that show an empty box.
Widget testDefaultEmptyBuilder(
  BuildContext context,
  VoidCallback? onRefresh,
  bool isSliver,
) {
  return const SizedBox();
}
