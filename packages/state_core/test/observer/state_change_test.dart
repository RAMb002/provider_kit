import 'package:state_core/state_core.dart';
import 'package:test/test.dart';

void main() {
  group('StateChange', () {
    test('exposes previous and next', () {
      const StateChange<int> change = StateChange<int>(previous: 0, next: 1);

      expect(change.previous, 0);
      expect(change.next, 1);
    });

    test('is equal to itself', () {
      final StateChange<List<int>> change = StateChange<List<int>>(
        previous: <int>[0],
        next: <int>[1],
      );

      expect(change == change, isTrue);
    });

    test('is equal to a change with the same states', () {
      const StateChange<int> change = StateChange<int>(previous: 0, next: 1);
      final StateChange<int> same = StateChange<int>(previous: 0, next: 1);

      expect(change, same);
      expect(change.hashCode, same.hashCode);
    });

    test('compares equal in both directions across type arguments', () {
      const StateChange<int> typed = StateChange<int>(previous: 0, next: 1);
      const StateChange<Object?> untyped = StateChange<Object?>(
        previous: 0,
        next: 1,
      );

      expect(typed == untyped, isTrue);
      expect(untyped == typed, isTrue);
    });

    test('is not equal when previous or next differs', () {
      const StateChange<int> change = StateChange<int>(previous: 0, next: 1);

      expect(change, isNot(const StateChange<int>(previous: 1, next: 1)));
      expect(change, isNot(const StateChange<int>(previous: 0, next: 2)));
      expect(change, isNot(Object()));
    });

    test('describes the change', () {
      const StateChange<int> change = StateChange<int>(previous: 0, next: 1);

      expect(change.toString(), 'StateChange(0 -> 1)');
    });
  });
}
