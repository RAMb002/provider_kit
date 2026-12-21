import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Delivers listener callbacks in order, and holds them back while the
/// initial listener call is pending.
///
/// [dispatch] calls a callback right away. After [begin], callbacks are queued
/// instead, until [flush] delivers them or [clear] drops them.
@internal
final class ListenerQueue {
  final List<VoidCallback> _callbacks = [];

  bool _pending = false;

  /// Starts holding back the callbacks passed to [dispatch].
  void begin() {
    _pending = true;
  }

  /// Calls [callback] now, or queues it while callbacks are held back.
  void dispatch(VoidCallback callback) {
    if (_pending) {
      _callbacks.add(callback);
      return;
    }

    callback();
  }

  /// Calls [initialCallback] after the current frame, then delivers the
  /// callbacks queued meanwhile, in order.
  ///
  /// Nothing is called once [isMounted] returns `false`.
  void scheduleInitialListener({
    required VoidCallback initialCallback,
    required bool Function() isMounted,
  }) {
    begin();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (!isMounted()) return;

        initialCallback();
        flush(isMounted: isMounted);
      } finally {
        clear();
      }
    });
  }

  /// Calls the queued callbacks in order, then stops holding callbacks back.
  ///
  /// Stops early once [isMounted] returns `false`. A callback queued by
  /// another callback during the flush is delivered too.
  void flush({required bool Function() isMounted}) {
    try {
      int index = 0;

      while (index < _callbacks.length) {
        if (!isMounted()) return;

        final VoidCallback callback = _callbacks[index];
        index++;

        callback();
      }
    } finally {
      clear();
    }
  }

  /// Drops the queued callbacks and stops holding callbacks back.
  void clear() {
    _callbacks.clear();
    _pending = false;
  }
}
