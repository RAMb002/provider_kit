import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/home_page.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Without builders of their own, the async widgets show the built-in
    // loading, error and empty widgets. Only the initial state is set here.
    return AsyncStateWidgetDefaults(
      initialBuilder: (context, isSliver) =>
          const Center(child: Text('Tap Load')),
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
