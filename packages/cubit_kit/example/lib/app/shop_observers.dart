import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Prints the changes and errors of every Cubit and Bloc.
class ShopBlocObserver extends BlocObserver {
  const ShopBlocObserver();

  @override
  void onChange(BlocBase<Object?> bloc, Change<Object?> change) {
    super.onChange(bloc, change);
    debugPrint('${bloc.runtimeType}: ${change.nextState}');
  }

  @override
  void onError(BlocBase<Object?> bloc, Object error, StackTrace stackTrace) {
    super.onError(bloc, error, stackTrace);
    debugPrint('${bloc.runtimeType} failed: $error');
  }
}

/// Prints the changes of every mutation.
class ShopMutationObserver extends StateObserver {
  const ShopMutationObserver();

  @override
  void onChange(StateSource<Object?> source, StateChange<Object?> change) {
    super.onChange(source, change);
    debugPrint('${source.runtimeType}: ${change.next}');
  }
}
