import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/items_bloc.dart';

/// Creates a transformer for the events of any type.
typedef _Transformer = EventTransformer<E>? Function<E>();

EventTransformer<E>? _defaultTransformer<E>() => null;

const Map<String, _Transformer> _transformers = {
  'the default transformer': _defaultTransformer,
  'concurrent': concurrent,
  'droppable': droppable,
  'restartable': restartable,
  'sequential': sequential,
};

/// What a scenario does, one step after another.
typedef _Step = FutureOr<Object?> Function(ItemsBloc bloc);

final Map<String, List<_Step>> _scenarios = {
  'two refreshes': [
    (bloc) => bloc.itemsTask.refresh(),
    (bloc) => bloc.itemsTask.refresh(),
  ],
  'a rebuild during a refresh': [
    (bloc) => bloc.itemsTask.refresh(),
    (bloc) => bloc.itemsTask.rebuild(),
    (bloc) => bloc.itemsTask.refresh(),
  ],
  'a filter change during a load': [
    (bloc) => bloc.itemsTask.refresh(),
    (bloc) => bloc.add(const FilterChanged('b')),
    (bloc) => bloc.itemsTask.refresh(),
  ],
  'two filter changes': [
    (bloc) => bloc
      ..add(const FilterChanged('b'))
      ..add(const FilterChanged('c')),
    (bloc) => bloc.itemsTask.rebuild(),
    (bloc) => bloc.add(const FilterChanged('d')),
  ],
  'a reload after a write': [
    (bloc) => bloc.add(const ItemsRequested()),
    (bloc) => bloc.handle((_) => bloc.itemsTask.invalidate()),
    (bloc) => bloc.itemsTask.refresh(),
  ],
  'a reload after a write outside a handler': [
    (bloc) => bloc.add(const ItemsRequested()),
    (bloc) => bloc.itemsTask.invalidate(),
    (bloc) => bloc.itemsTask.refresh(),
    (bloc) => bloc.itemsTask.invalidate(),
  ],
  'a stop and a new start': [
    (bloc) => bloc.add(const ItemsRequested()),
    (bloc) => bloc.itemsTask
      ..stopBuild()
      ..startBuild(),
    (bloc) => bloc.itemsTask.ensureLoaded(),
  ],
  'a stop and a reload in a handler': [
    (bloc) => bloc.itemsTask.refresh(),
    (bloc) => bloc.handle((_) {
      bloc.itemsTask.stopBuild();
      return bloc.itemsTask.refresh();
    }),
    (bloc) => bloc.itemsTask.invalidate(),
  ],
  'handlers that need the data': [
    (bloc) => bloc.handle((_) => bloc.itemsTask.ensureLoaded()),
    (bloc) => bloc.add(const FilterChanged('b')),
    (bloc) => bloc.handle((_) => bloc.itemsTask.ensureLoaded()),
    (bloc) => bloc.itemsTask.ensureLoaded(),
  ],
};

/// The transformers that never drop an event.
final Map<String, _Transformer> _keepingTransformers = {
  for (final MapEntry(key: String name, value: transformer)
      in _transformers.entries)
    if (name != 'droppable') name: transformer,
};

void main() {
  /// Runs [steps] with [microtasks] between them, and waits for every call.
  Future<void> run(ItemsBloc bloc, List<_Step> steps, int microtasks) async {
    final List<Future<Object?>> calls = [];

    for (final _Step step in steps) {
      final FutureOr<Object?> call = step(bloc);
      if (call is Future<Object?>) calls.add(call);
      for (int i = 0; i < microtasks; i++) {
        await null;
      }
    }

    await Future.wait(calls).timeout(const Duration(seconds: 1));
    await pumpEventQueue();
  }

  ItemsBloc createBloc(_Transformer transformer) {
    return closeAfterTest(
      ItemsBloc(
        onItemsRequested: transformer(),
        onFilterChanged: transformer(),
        onHandled: transformer(),
      ),
    );
  }

  test('A load that starts just as its handler ends is not lost', () async {
    for (int microtasks = 0; microtasks < 10; microtasks++) {
      final ItemsBloc bloc = closeAfterTest(ItemsBloc())
        ..load = () async => 'data';

      Future<void> loadLater() async {
        for (int i = 0; i < microtasks; i++) {
          await null;
        }
        await bloc.itemsTask.refresh();
      }

      bloc.handle((_) => unawaited(loadLater()));
      await pumpEventQueue();

      final String reason = 'with $microtasks microtasks';
      expect(show(bloc.state.items), 'data data', reason: reason);
      expect(bloc.errors, isEmpty, reason: reason);
      await bloc.close();
    }
  });

  for (final MapEntry(key: String name, value: transformer)
      in _keepingTransformers.entries) {
    test('With $name, an invalidate always loads the changed data', () async {
      for (final bool isInHandler in [true, false]) {
        for (int microtasks = 0; microtasks < 25; microtasks++) {
          String saved = 'old';
          final ItemsBloc bloc = createBloc(transformer);
          bloc.load = () async {
            final String loaded = saved;
            for (int i = 0; i < 6; i++) {
              await null;
            }
            return loaded;
          };

          await run(bloc, [
            (bloc) => bloc.add(const ItemsRequested()),
            (bloc) {
              saved = 'new';
              if (!isInHandler) return bloc.itemsTask.invalidate();
              bloc.handle((_) => bloc.itemsTask.invalidate());
              return null;
            },
          ], microtasks);

          expect(
            show(bloc.state.items),
            'data new',
            reason: 'with $microtasks microtasks, in a handler: $isInHandler',
          );
          await bloc.close();
        }
      }
    });
  }

  for (final MapEntry(key: String name, value: transformer)
      in _transformers.entries) {
    group('With $name', () {
      for (final MapEntry(key: String scenario, value: steps)
          in _scenarios.entries) {
        test('$scenario always end with the right data', () async {
          for (int microtasks = 0; microtasks < 25; microtasks++) {
            final ItemsBloc bloc = createBloc(transformer);
            bloc.load = () async {
              final String filter = bloc.state.filter;
              for (int i = 0; i < 3; i++) {
                await null;
              }
              return 'of $filter';
            };

            await run(bloc, steps, microtasks);

            final String reason = 'with $microtasks microtasks in between';
            expect(
              show(bloc.state.items),
              'data of ${bloc.state.filter}',
              reason: reason,
            );
            expect(bloc.errors, isEmpty, reason: reason);
            expect(bloc.added.length, lessThan(12), reason: reason);
            await bloc.close();
          }
        });

        test('$scenario always end when every load fails', () async {
          for (int microtasks = 0; microtasks < 25; microtasks++) {
            final ItemsBloc bloc = createBloc(transformer)
              ..load = () async {
                for (int i = 0; i < 3; i++) {
                  await null;
                }
                throw 'offline';
              };

            await run(
              bloc,
              // Outside a handler, ensureLoaded fails with the load.
              [
                for (final _Step step in steps)
                  (bloc) {
                    final FutureOr<Object?> call = step(bloc);
                    return call is Future<String>
                        ? call.then((_) => null, onError: (_) => null)
                        : call;
                  },
              ],
              microtasks,
            );

            final String reason = 'with $microtasks microtasks in between';
            expect(show(bloc.state.items), 'error offline', reason: reason);
            expect(bloc.errors, everyElement('offline'), reason: reason);
            expect(bloc.added.length, lessThan(12), reason: reason);
            await bloc.close();
          }
        });
      }
    });
  }
}
