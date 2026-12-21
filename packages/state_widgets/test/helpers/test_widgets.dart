import 'package:flutter/widgets.dart';

/// Calls [onInit] from `initState`, to change a state while the tree builds.
class StateChangeDuringInit extends StatefulWidget {
  /// Creates a widget that calls [onInit] from `initState`.
  const StateChangeDuringInit({super.key, required this.onInit});

  /// Called once, from `initState`.
  final VoidCallback onInit;

  @override
  State<StateChangeDuringInit> createState() => _StateChangeDuringInitState();
}

class _StateChangeDuringInitState extends State<StateChangeDuringInit> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

/// A minimal app for tests that need a [Navigator], such as showing a dialog.
class TestApp extends StatelessWidget {
  /// Creates an app showing [home].
  const TestApp({super.key, required this.home});

  /// The first page of the app.
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
      ),
      home: home,
    );
  }
}

/// A tappable box for tests.
class TestButton extends StatelessWidget {
  /// Creates a box that calls [onPressed] when tapped.
  const TestButton({super.key, required this.onPressed, this.child});

  /// Called when the box is tapped.
  final VoidCallback? onPressed;

  /// Shown inside the box.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: SizedBox(width: 40, height: 40, child: child),
    );
  }
}
