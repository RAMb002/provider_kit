import 'package:material_ui/material_ui.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/app/shop_app.dart';
import 'package:provider_kit_example/data/shop_exceptions.dart';

void main() {
  ProviderKit.configure(
    // Prints every notifier's creation, changes, errors, and disposal.
    observer: const DebugNotifierObserver(),
    // Turns the API's errors into the messages the error views show.
    errorInfoMapper: shopErrorInfo,
  );

  runApp(const ShopApp());
}
