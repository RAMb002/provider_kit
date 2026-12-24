import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:state_core/state_core.dart'
    show StateSource, StateSourceListener, StateSubscription;

/// Makes a Cubit or a Bloc a [StateSource], so the state widgets can listen
/// to it.
///
/// `SourceCubit`, `SourceBloc`, `FutureCubit`, and `StreamCubit` already
/// include it. Add it to a class that keeps another base class:
///
/// ```dart
/// class CounterCubit extends Cubit<int> with BlocSourceMixin<int> {
///   CounterCubit() : super(0);
///
///   void increment() => emit(state + 1);
/// }
/// ```
mixin BlocSourceMixin<State> on BlocBase<State> implements StateSource<State> {
  @override
  StateSubscription subscribe(StateSourceListener<State> listener) {
    return StateSubscription(stream.listen(listener).cancel);
  }
}
