import 'package:material_ui/material_ui.dart';
import 'package:state_widgets_example/examples/async_state/async_state_builder_example.dart';
import 'package:state_widgets_example/examples/async_state/async_state_consumer_example.dart';
import 'package:state_widgets_example/examples/async_state/async_state_listener_example.dart';
import 'package:state_widgets_example/examples/async_state/async_state_view_example.dart';
import 'package:state_widgets_example/examples/async_state/defaults_override_example.dart';
import 'package:state_widgets_example/examples/async_state/combined_async_state_builder_example.dart';
import 'package:state_widgets_example/examples/nested_state_listener_example.dart';
import 'package:state_widgets_example/examples/state/combined_state_builder_example.dart';
import 'package:state_widgets_example/examples/state/state_builder_example.dart';
import 'package:state_widgets_example/examples/state/state_consumer_example.dart';
import 'package:state_widgets_example/examples/state/state_listener_example.dart';
import 'package:state_widgets_example/examples/state/watch_builder_example.dart';

/// Lists the examples, and opens the one tapped.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('state_widgets')),
      body: ListView(
        children: const [
          _Section('State widgets'),
          _ExampleTile('StateBuilder', StateBuilderExample()),
          _ExampleTile('StateListener', StateListenerExample()),
          _ExampleTile('StateConsumer', StateConsumerExample()),
          _ExampleTile('StateBuilder.combine', CombinedStateBuilderExample()),
          _ExampleTile('WatchBuilder', WatchBuilderExample()),
          _Section('Async state widgets'),
          _ExampleTile('AsyncStateBuilder', AsyncStateBuilderExample()),
          _ExampleTile('AsyncStateListener', AsyncStateListenerExample()),
          _ExampleTile('AsyncStateConsumer', AsyncStateConsumerExample()),
          _ExampleTile('AsyncStateView', AsyncStateViewExample()),
          _ExampleTile(
            'AsyncStateBuilder.combine',
            CombinedAsyncStateBuilderExample(),
          ),
          _ExampleTile(
            'AsyncStateWidgetDefaults.override',
            DefaultsOverrideExample(),
          ),
          _Section('State and async state widgets'),
          _ExampleTile('NestedStateListener', NestedStateListenerExample()),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _ExampleTile extends StatelessWidget {
  const _ExampleTile(this.title, this.example);

  final String title;
  final Widget example;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (context) => example)),
    );
  }
}
