import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/app/shop_app.dart';
import 'package:cubit_kit_example/app/shop_observers.dart';
import 'package:cubit_kit_example/data/shop_exceptions.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Bloc.observer = const ShopBlocObserver();

  CubitKit.configure(
    mutationObserver: const ShopMutationObserver(),
    // Turns the API's errors into the messages the error views show.
    errorInfoMapper: shopErrorInfo,
  );

  runApp(const ShopApp());
}
