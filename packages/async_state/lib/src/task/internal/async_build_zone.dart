import 'dart:async';

import 'package:meta/meta.dart';

/// Knows which build of a task the running code belongs to.
///
/// The build's token is stored in a [Zone], which follows asynchronous code.
/// So [currentToken] is also right after an `await` inside the build.
@internal
final class AsyncBuildZone {
  /// Every task shares this key, so a build started inside another task's
  /// build belongs only to its own task.
  static final Object _key = Object();

  /// The token of this task's build that the running code belongs to, or
  /// `null` when it doesn't belong to one.
  int? get currentToken {
    final Object? build = Zone.current[_key];

    return build is _ZoneBuild && identical(build.zone, this)
        ? build.token
        : null;
  }

  /// Runs [body] as part of the build for [token].
  R runInBuild<R>(int token, R Function() body) {
    final _ZoneBuild build = (zone: this, token: token);
    return runZoned(body, zoneValues: <Object?, Object?>{_key: build});
  }

  /// Runs [body] outside any build.
  void runOutside(void Function() body) {
    runZoned(body, zoneValues: <Object?, Object?>{_key: null});
  }
}

/// A build and the task it belongs to, identified by its [AsyncBuildZone].
typedef _ZoneBuild = ({AsyncBuildZone zone, int token});
