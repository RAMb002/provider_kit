import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/search_field.dart';
import 'package:change_notifier_kit_example/widgets/store_list_view.dart';
import 'package:material_ui/material_ui.dart';

/// Refreshes a failed task when the device is back online.
///
/// Written once on `AsyncTask`, it works with every `FutureTask` and
/// `StreamTask`, without any notifier.
mixin RefreshWhenOnlineTask<T> on AsyncTask<T> {
  StateSource<bool> get connection;

  StateSubscription? _subscription;

  @override
  void onInitialize() {
    super.onInitialize();
    _subscription = connection.subscribe((isOnline) {
      if (isOnline && state.isError) refresh();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class OnlineFutureTask<T> extends FutureTask<T> with RefreshWhenOnlineTask<T> {
  OnlineFutureTask({
    required this.connection,
    required super.build,
    required super.getState,
    required super.setState,
  });

  @override
  final StateSource<bool> connection;
}

/// A `State` that owns a text controller and a task, both disposed with it
/// through `disposeWith`, and searches with `debounceRun` as you type.
class StoreFinderExample extends StatefulWidget {
  const StoreFinderExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<StoreFinderExample> createState() => _StoreFinderExampleState();
}

class _StoreFinderExampleState extends State<StoreFinderExample>
    with StateResourcesMixin<StoreFinderExample> {
  late final TextEditingController postcode = TextEditingController(
    text: 'EC1A 1BB',
  ).disposeWith(this);

  late final OnlineFutureTask<List<Store>> stores =
      OnlineFutureTask<List<Store>>(
        connection: widget.api.network.isOnline,
        build: () => widget.api.findStores(postcode.text),
        getState: () => _stores,
        setState: (state) => setState(() => _stores = state),
      ).disposeWith(this);

  AsyncState<List<Store>> _stores = const AsyncLoading();

  @override
  void initState() {
    super.initState();
    stores.startBuild();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SearchField(
          controller: postcode,
          hintText: 'Postcode',
          icon: Icons.location_on_outlined,
          onChanged: (_) => debounceRun(stores.rebuild),
        ),
        Expanded(
          child: AsyncStateView(
            state: _stores,
            operations: stores,
            dataBuilder: (context, stores, child) => StoreListView(stores),
          ),
        ),
      ],
    );
  }
}
