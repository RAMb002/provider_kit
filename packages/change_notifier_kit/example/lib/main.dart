import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/app/shop_app.dart';
import 'package:change_notifier_kit_example/data/shop_exceptions.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  ChangeNotifierKit.configure(
    // Prints every notifier's creation, changes, errors, and disposal.
    observer: const DebugNotifierObserver(),
    // Turns the API's errors into the messages the error views show.
    errorInfoMapper: shopErrorInfo,
  );

  runApp(const ShopApp());
}
