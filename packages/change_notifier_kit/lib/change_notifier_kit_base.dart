/// Advanced extension API for ChangeNotifierKit.
///
/// Exposes base classes and extension contracts for developers creating
/// custom state-based and view-state-based widgets.
///
/// Import this alongside `change_notifier_kit.dart` to access
/// the supporting state types, callbacks, and utilities.

library;

export 'src/core/index.dart' show NotifierBase;
export 'src/state/index.dart'
    show
        StateListenerBase,
        StateBuilderBase,
        StateConsumerBase,
        MultiStateListenerBase,
        MultiStateBuilderBase,
        MultiStateConsumerBase;
export 'src/view_state/index.dart'
    show
        ViewStateListenerBase,
        ViewStateBuilderBase,
        ViewStateConsumerBase,
        MultiViewStateListenerBase,
        MultiViewStateBuilderBase,
        MultiViewStateConsumerBase;
export 'src/view_state/multi_view_state/multi_view_state_snapshot.dart'
    show MultiViewStateAggregateSnapshot, MultiViewStateAggregateStatus;
