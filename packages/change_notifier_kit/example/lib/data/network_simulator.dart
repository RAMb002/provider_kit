import 'package:change_notifier_kit/change_notifier_kit.dart';

/// A network condition the fake shop API can simulate.
enum NetworkCondition {
  offline('Offline'),
  slowNetwork('Slow network'),
  failNextRequest('Fail next request'),
  noResults('Return no results');

  const NetworkCondition(this.label);

  final String label;
}

/// The network conditions of the fake shop API, set from the Simulate menu.
class NetworkSimulator extends ResourceNotifier {
  /// Whether the device is online.
  late final StateField<bool> isOnline = stateField(true);

  /// Makes requests take a few seconds.
  late final StateField<bool> isSlow = stateField(false);

  /// Makes the next request fail with a server error.
  late final StateField<bool> failNextRequest = stateField(false);

  /// Makes list requests return no results.
  late final StateField<bool> returnNoResults = stateField(false);

  /// Whether [condition] is on.
  bool isOn(NetworkCondition condition) {
    return switch (condition) {
      NetworkCondition.offline => !isOnline.state,
      NetworkCondition.slowNetwork => isSlow.state,
      NetworkCondition.failNextRequest => failNextRequest.state,
      NetworkCondition.noResults => returnNoResults.state,
    };
  }

  /// Turns [condition] on or off.
  void toggle(NetworkCondition condition) {
    final StateField<bool> field = switch (condition) {
      NetworkCondition.offline => isOnline,
      NetworkCondition.slowNetwork => isSlow,
      NetworkCondition.failNextRequest => failNextRequest,
      NetworkCondition.noResults => returnNoResults,
    };
    field.state = !field.state;
  }
}
