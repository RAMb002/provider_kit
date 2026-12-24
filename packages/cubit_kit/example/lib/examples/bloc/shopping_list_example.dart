import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/feedback.dart';
import 'package:cubit_kit_example/widgets/shopping_item_tile.dart';
import 'package:cubit_kit_example/widgets/submit_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

sealed class ShoppingListEvent {
  const ShoppingListEvent();
}

/// Loads the list. The retry button adds it too.
final class ListRequested extends ShoppingListEvent {
  const ListRequested();
}

final class SortChanged extends ShoppingListEvent {
  const SortChanged({required this.sortedByName});

  final bool sortedByName;
}

final class ItemAdded extends ShoppingListEvent {
  const ItemAdded(this.name);

  final String name;
}

final class ItemRemoved extends ShoppingListEvent {
  const ItemRemoved(this.id);

  final int id;
}

typedef ShoppingListState = ({
  bool sortedByName,
  AsyncState<List<ShoppingItem>> items,
});

/// Loads, sorts, and changes a list, all in event handlers.
class ShoppingListBloc
    extends SourceBloc<ShoppingListEvent, ShoppingListState> {
  ShoppingListBloc(this.api)
    : super((sortedByName: false, items: const AsyncLoading())) {
    on<ListRequested>((event, emit) => itemsTask.refresh());
    on<SortChanged>((event, emit) {
      emit((sortedByName: event.sortedByName, items: state.items));
      return itemsTask.rebuild();
    });
    on<ItemAdded>(_onItemAdded);
    on<ItemRemoved>(_onItemRemoved);
  }

  final ShopApi api;

  // ignore: experimental_member_use
  late final FutureTask<List<ShoppingItem>> itemsTask = futureTask(
    build: () => api.fetchShoppingList(sortedByName: state.sortedByName),
    loadEvent: const ListRequested(),
    select: (state) => state.items,
    update: (state, items) => (sortedByName: state.sortedByName, items: items),
  );

  late final Mutation<void> addMutation = mutation();

  /// One mutation for each item, so that each row shows its own progress.
  late final MutationGroup<void> removeMutations = mutationGroup();

  /// Adds the item, then loads the list again.
  Future<void> _onItemAdded(
    ItemAdded event,
    Emitter<ShoppingListState> emit,
  ) async {
    final MutationResult<void> result = await addMutation.run(
      () => api.addItem(event.name),
    );
    if (result is MutationSucceeded<void>) {
      itemsTask.invalidate();
      await itemsTask.refresh();
    }
  }

  /// Removes the item, then takes it out of the loaded list.
  Future<void> _onItemRemoved(
    ItemRemoved event,
    Emitter<ShoppingListState> emit,
  ) async {
    final MutationResult<void> result = await removeMutations(event.id)
        .run(() => api.removeItem(event.id));
    final List<ShoppingItem>? items = state.items.dataOrNull;
    if (result is! MutationSucceeded<void> || items == null) return;

    emit((
      sortedByName: state.sortedByName,
      items: AsyncData([
        for (final ShoppingItem item in items)
          if (item.id != event.id) item,
      ]),
    ));
  }
}

/// `SourceBloc` with a `futureTask` and mutations: every state is emitted by
/// an event handler.
class ShoppingListExample extends StatelessWidget {
  const ShoppingListExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          ShoppingListBloc(context.read<ShopApi>())..add(const ListRequested()),
      child: const Column(
        children: [
          _AddItemField(),
          _SortSwitch(),
          Expanded(child: _ItemList()),
        ],
      ),
    );
  }
}

class _AddItemField extends StatelessWidget {
  const _AddItemField();

  @override
  Widget build(BuildContext context) {
    return StateConsumer(
      source: (context) => context.source<ShoppingListBloc>().addMutation,
      listener: showFailure,
      builder: (context, add, child) => SubmitField(
        label: 'Add an item',
        icon: Icons.add_rounded,
        isBusy: add.isLoading,
        onSubmitted: (name) =>
            context.read<ShoppingListBloc>().add(ItemAdded(name)),
      ),
    );
  }
}

class _SortSwitch extends StatelessWidget {
  const _SortSwitch();

  @override
  Widget build(BuildContext context) {
    return StateBuilder.select(
      source: (context) => context.source<ShoppingListBloc>(),
      selector: (state) => state.sortedByName,
      builder: (context, sortedByName, child) => SwitchListTile(
        title: const Text('Sort by name'),
        value: sortedByName,
        onChanged: (sortedByName) => context.read<ShoppingListBloc>().add(
          SortChanged(sortedByName: sortedByName),
        ),
      ),
    );
  }
}

class _ItemList extends StatelessWidget {
  const _ItemList();

  @override
  Widget build(BuildContext context) {
    return StateBuilder.select(
      source: (context) => context.source<ShoppingListBloc>(),
      selector: (state) => state.items,
      builder: (context, items, child) => AsyncStateView(
        state: items,
        operations: context.source<ShoppingListBloc>().itemsTask,
        dataBuilder: (context, items, child) => ListView(
          children: [
            for (final ShoppingItem item in items)
              _ItemRow(item, key: ValueKey(item.id)),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(this.item, {super.key});

  final ShoppingItem item;

  @override
  Widget build(BuildContext context) {
    return StateConsumer(
      source: (context) =>
          context.source<ShoppingListBloc>().removeMutations(item.id),
      listener: showFailure,
      builder: (context, remove, child) => ShoppingItemTile(
        item,
        isRemoving: remove.isLoading,
        onRemove: () =>
            context.read<ShoppingListBloc>().add(ItemRemoved(item.id)),
      ),
    );
  }
}
