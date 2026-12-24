import 'package:cubit_kit/cubit_kit.dart';

/// A network condition the fake shop API can simulate.
enum NetworkCondition {
  offline('Offline'),
  slowNetwork('Slow network'),
  failNextRequest('Fail next request'),
  noResults('Return no results');

  const NetworkCondition(this.label);

  final String label;
}

/// The network conditions that are on, set from the Simulate menu.
class NetworkCubit extends SourceCubit<Set<NetworkCondition>> {
  NetworkCubit() : super(const {});

  /// Whether the device is online, whenever that changes.
  Stream<bool> get onlineChanges {
    return stream.map((_) => !isOn(NetworkCondition.offline)).distinct();
  }

  /// Whether [condition] is on.
  bool isOn(NetworkCondition condition) => state.contains(condition);

  /// Turns [condition] on or off.
  void toggle(NetworkCondition condition) {
    emit(
      isOn(condition) ? state.difference({condition}) : {...state, condition},
    );
  }
}
