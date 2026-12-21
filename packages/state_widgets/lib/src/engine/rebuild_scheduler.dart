import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Rebuilds a widget now, or after the current frame when a change arrives
/// while the frame is being built.
///
/// Requests made during the same frame are merged into one rebuild.
@internal
final class RebuildScheduler {
  bool _scheduled = false;

  /// Calls [rebuild], or schedules it after the current frame when the
  /// framework is building, laying out, or painting.
  ///
  /// Does nothing once [isMounted] returns `false`.
  void request({
    required bool Function() isMounted,
    required VoidCallback rebuild,
  }) {
    if (!isMounted()) return;

    if (SchedulerBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      rebuild();
      return;
    }

    if (_scheduled) return;

    _scheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;

      if (isMounted()) rebuild();
    });
  }
}
