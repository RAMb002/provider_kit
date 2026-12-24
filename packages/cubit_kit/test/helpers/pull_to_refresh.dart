import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A page whose [child] can be pulled down to call [onRefresh].
Widget refreshable({
  required Future<void> Function() onRefresh,
  required Widget child,
}) {
  return MaterialApp(
    home: Scaffold(
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [SizedBox(height: 300, child: child)],
        ),
      ),
    ),
  );
}

/// Pulls the only list down far enough to refresh.
Future<void> pullDown(WidgetTester tester) {
  return tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
}
