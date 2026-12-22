# state_widgets examples

One small page for each widget of [state_widgets](../).

```sh
flutter run
```

```
lib/
├── main.dart          The app's default widgets, with AsyncStateWidgetDefaults
├── home_page.dart     The list of examples
├── notifier.dart      A minimal StateSource, which every widget works with
├── examples/
│   ├── state/         StateBuilder, StateListener, StateConsumer, .combine,
│   │                  WatchBuilder
│   ├── async_state/   AsyncStateBuilder, AsyncStateListener, AsyncStateConsumer,
│   │                  AsyncStateView, .combine, AsyncStateWidgetDefaults.override
│   └── nested_state_listener_example.dart
│                      NestedStateListener, with both kinds of listener
├── data/              A fake loader with a one-second delay
└── widgets/           Small widgets the examples share
```

The async examples have buttons to load data, load nothing, or fail.
