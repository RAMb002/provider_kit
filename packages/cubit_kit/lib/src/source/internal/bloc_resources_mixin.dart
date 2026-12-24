import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';
import 'package:state_core/state_core.dart' show ResourceOwner, ResourceScope;

/// Owns the resources of a Cubit or a Bloc, and disposes them when it closes.
@internal
mixin BlocResourcesMixin<State> on BlocBase<State> implements ResourceScope {
  late final ResourceOwner _resourceOwner = ResourceOwner();

  /// Calls [dispose] when this closes.
  ///
  /// Used by `disposeWith`; call `disposeWith` instead.
  @internal
  @override
  void ownResource(void Function() dispose) {
    _resourceOwner.own(dispose, onDispose: (callback) => callback());
  }

  /// Disposes every resource, then closes.
  ///
  /// It still closes when a resource throws. The returned future then fails
  /// with that error.
  @override
  @mustCallSuper
  Future<void> close() async {
    try {
      _resourceOwner.dispose();
    } finally {
      await super.close();
    }
  }
}
