import 'package:change_notifier_kit_example/app/home_page.dart';
import 'package:change_notifier_kit_example/widgets/shop_state_defaults.dart';
import 'package:material_ui/material_ui.dart';

/// The example app.
class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ShopStateDefaults(
      child: MaterialApp(
        title: 'change_notifier_kit examples',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5)),
          snackBarTheme: const SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
          ),
        ),
        home: const HomePage(),
      ),
    );
  }
}
