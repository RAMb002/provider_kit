import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/home_page.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    // The widgets every async widget shows for the states it has no builder
    // for.
    return AsyncStateWidgetDefaults(
      initialBuilder: (context, isSliver) =>
          const _StateMessage(Text('Tap Load')),
      loadingBuilder: (context, details, isSliver) => _StateMessage(
        Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            CircularProgressIndicator(value: details.progress),
            Text(details.message ?? ''),
          ],
        ),
      ),
      errorBuilder: (context, details, isSliver) => _StateMessage(
        Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(details.message),
            if (details.onRetry case final VoidCallback onRetry)
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
      emptyBuilder: (context, isSliver) =>
          const _StateMessage(Text('Nothing here')),
      child: MaterialApp(
        title: 'state_widgets examples',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          snackBarTheme: const SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
          ),
        ),
        home: const HomePage(),
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    );
  }
}
