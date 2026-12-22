import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/data/fake_loader.dart';
import 'package:state_widgets_example/notifier.dart';

/// [LoadButtons] for [notifier]: they show its state, and set it.
class LoadControls extends StatelessWidget {
  const LoadControls({
    super.key,
    required this.notifier,
    this.items = fruits,
    this.label,
  });

  final Notifier<AsyncState<List<String>>> notifier;
  final List<String> items;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return StateBuilder(
      source: (context) => notifier,
      builder: (context, state, child) => LoadButtons(
        state: state,
        emit: (next) => notifier.state = next,
        items: items,
        label: label,
      ),
    );
  }
}

/// Shows [state], with buttons that load [items], load nothing, or fail.
///
/// The button that matches the state is filled.
class LoadButtons extends StatelessWidget {
  const LoadButtons({
    super.key,
    required this.state,
    required this.emit,
    this.items = fruits,
    this.label,
  });

  final AsyncState<List<String>> state;
  final ValueSetter<AsyncState<List<String>>> emit;
  final List<String> items;

  /// Names what the buttons load, when a page has several rows of them.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final String? label = this.label;
    final _Load? selected = switch (state) {
      AsyncData(:final List<String> data) =>
        data.isEmpty ? _Load.empty : _Load.data,
      AsyncError() => _Load.error,
      _ => null,
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  if (label != null)
                    Text(label, style: Theme.of(context).textTheme.titleSmall),
                  _StateLabel(state),
                ],
              ),
            ),
            for (final _Load load in _Load.values)
              _LoadButton(
                load,
                isSelected: load == selected,
                onPressed: () => loadItems(
                  emit,
                  load == _Load.empty ? const [] : items,
                  fail: load == _Load.error,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _Load {
  data('Load'),
  empty('Empty'),
  error('Fail');

  const _Load(this.label);

  final String label;
}

class _LoadButton extends StatelessWidget {
  const _LoadButton(
    this.load, {
    required this.isSelected,
    required this.onPressed,
  });

  final _Load load;
  final bool isSelected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final Widget child = Text(load.label);
    if (!isSelected) {
      return OutlinedButton(onPressed: onPressed, child: child);
    }

    final ColorScheme colors = Theme.of(context).colorScheme;
    return FilledButton(
      style: load == _Load.error
          ? FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            )
          : null,
      onPressed: onPressed,
      child: child,
    );
  }
}

/// The name of the state, with a dot in its color.
class _StateLabel extends StatelessWidget {
  const _StateLabel(this.state);

  final AsyncState<List<String>> state;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (String name, Color color) = switch (state) {
      AsyncInitial() => ('AsyncInitial', colors.outline),
      AsyncLoading() => ('AsyncLoading', colors.secondary),
      AsyncData(:final List<String> data) when data.isEmpty => (
        'AsyncData, empty',
        colors.tertiary,
      ),
      AsyncData() => ('AsyncData', colors.primary),
      AsyncError() => ('AsyncError', colors.error),
    };

    return Row(
      spacing: 6,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 8),
        ),
        Flexible(
          child: Text(
            name,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
