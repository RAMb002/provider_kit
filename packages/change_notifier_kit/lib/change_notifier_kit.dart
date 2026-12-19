/// ChangeNotifierKit is a Flutter toolkit built on `ChangeNotifier` and
/// `Listenable`. It provides reusable notifiers, reactive widgets, and
/// lifecycle utilities for building simple, predictable, and maintainable
/// applications.

library;

export 'package:rate_kit/rate_kit.dart';

export 'src/base/index.dart';
export 'src/cache/index.dart';
export 'src/core/index.dart' hide NotifierBase;
export 'src/errors/index.dart';
export 'src/mutation/index.dart';
export 'src/observer/index.dart';
export 'src/resources/index.dart';
export 'src/state/index.dart'
    hide
        StateListenerBase,
        StateBuilderBase,
        StateConsumerBase,
        MultiStateListenerBase,
        MultiStateBuilderBase,
        MultiStateConsumerBase;
export 'src/view_state/index.dart'
    hide
        ViewStateListenerBase,
        ViewStateBuilderBase,
        ViewStateConsumerBase,
        MultiViewStateListenerBase,
        MultiViewStateBuilderBase,
        MultiViewStateConsumerBase;
