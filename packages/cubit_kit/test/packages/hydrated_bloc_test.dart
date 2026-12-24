import 'dart:async';
import 'dart:convert';

import 'package:cubit_kit/cubit_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';

import '../helpers/items_bloc.dart';
import '../helpers/test_cubits.dart';

/// Keeps every state as JSON, like the storage of an app.
class _MemoryStorage implements Storage {
  final Map<String, String> values = {};

  @override
  Object? read(String key) {
    final String? value = values[key];
    return value == null ? null : jsonDecode(value);
  }

  @override
  Future<void> write(String key, Object? value) async {
    values[key] = jsonEncode(value);
  }

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> clear() async => values.clear();

  @override
  Future<void> close() async {}
}

/// Stores its data, but no loading or error state.
class _TodosCubit extends TestFutureCubit<List<String>>
    with HydratedMixin<AsyncState<List<String>>> {
  _TodosCubit(super.load) {
    hydrate();
  }

  @override
  AsyncState<List<String>> fromJson(Map<String, dynamic> json) {
    return AsyncData(List<String>.from(json['todos'] as List<dynamic>));
  }

  @override
  Map<String, dynamic>? toJson(AsyncState<List<String>> state) {
    return state.isData ? {'todos': state.data} : null;
  }
}

/// Stores the filter and the loaded items.
mixin _StoresItems on BlocBase<ItemsState>, HydratedMixin<ItemsState> {
  @override
  ItemsState fromJson(Map<String, dynamic> json) {
    return ItemsState(
      filter: json['filter'] as String,
      items: AsyncData(json['items'] as String),
    );
  }

  @override
  Map<String, dynamic>? toJson(ItemsState state) {
    final String? items = state.items.dataOrNull;
    return items == null ? null : {'filter': state.filter, 'items': items};
  }
}

class _ItemsCubit extends SourceCubit<ItemsState>
    with HydratedMixin<ItemsState>, _StoresItems {
  _ItemsCubit(this.load) : super(const ItemsState()) {
    hydrate();
    itemsTask.refresh();
  }

  final Future<String> Function(String filter) load;

  late final FutureTask<String> itemsTask = futureTask(
    build: () => load(state.filter),
    getState: () => state.items,
    setState: (items) => emit(state.copyWith(items: items)),
  );

  void setFilter(String filter) {
    emit(state.copyWith(filter: filter));
    itemsTask.rebuild();
  }
}

class _HydratedItemsBloc extends ItemsBloc
    with HydratedMixin<ItemsState>, _StoresItems {
  _HydratedItemsBloc() {
    hydrate();
  }
}

void main() {
  setUp(() => HydratedBloc.storage = _MemoryStorage());
  tearDown(() => HydratedBloc.storage = null);

  group('A hydrated FutureCubit', () {
    /// Leaves [todos] in the storage.
    Future<void> store(List<String> todos) async {
      final _TodosCubit cubit = _TodosCubit(() async => todos);
      await pumpEventQueue();
      await cubit.close();
    }

    test('starts with the stored data, and stores the new', () async {
      await store(['milk']);

      final Completer<List<String>> result = Completer();
      final _TodosCubit cubit = _TodosCubit(() => result.future);
      expect(cubit.state.dataOrNull, ['milk']);
      final List<AsyncState<List<String>>> states = [];
      cubit.subscribe(states.add);

      await pumpEventQueue();
      expect(cubit.builds, 1);
      expect(states, isEmpty);

      result.complete(['bread']);
      await pumpEventQueue();
      await cubit.close();
      expect(states.map((state) => state.dataOrNull), [
        ['bread'],
      ]);

      final _TodosCubit next = _TodosCubit(() async => []);
      addTearDown(next.close);
      expect(next.state.dataOrNull, ['bread']);
    });

    test('keeps the stored data when its build fails', () async {
      await store(['milk']);
      final _TodosCubit cubit = _TodosCubit(() async => throw 'offline');
      addTearDown(cubit.close);

      await pumpEventQueue();

      expect(cubit.state.dataOrNull, ['milk']);
      expect(cubit.errors, ['offline']);
    });

    test('works like any other when nothing is stored', () async {
      final _TodosCubit cubit = _TodosCubit(() async => throw 'offline');
      addTearDown(cubit.close);
      expect(cubit.state.isLoading, isTrue);

      await pumpEventQueue();

      expect(show(cubit.state), 'error offline');
      expect(HydratedBloc.storage.read(cubit.storageToken), isNull);
    });
  });

  test('A task of a hydrated Cubit uses and keeps the stored state', () async {
    final _ItemsCubit first = _ItemsCubit((filter) async => 'of $filter');
    first.setFilter('b');
    await pumpEventQueue();
    await first.close();

    final Completer<String> result = Completer();
    final List<String> filters = [];
    final _ItemsCubit second = _ItemsCubit((filter) {
      filters.add(filter);
      return result.future;
    });
    addTearDown(second.close);
    expect(show(second.state.items), 'data of b');
    expect(filters, ['b']);

    result.complete('new of b');
    await pumpEventQueue();
    expect(show(second.state.items), 'data new of b');
  });

  test('A task of a hydrated Bloc uses and keeps the stored state', () async {
    final _HydratedItemsBloc first = _HydratedItemsBloc();
    first
      ..load = (() async => 'of ${first.state.filter}')
      ..add(const FilterChanged('b'));
    await pumpEventQueue();
    await first.close();

    final _HydratedItemsBloc second = _HydratedItemsBloc();
    closeAfterTest(second);
    expect(show(second.state.items), 'data of b');

    second.add(const ItemsRequested());
    await pumpEventQueue();
    expect(second.transitions, isEmpty);
    second.completeLoad('new of b');
    await pumpEventQueue();

    expect(second.loads.single.filter, 'b');
    expect(second.transitions, ['ItemsRequested: data new of b']);
    expect(HydratedBloc.storage.read(second.storageToken), {
      'filter': 'b',
      'items': 'new of b',
    });
  });
}
