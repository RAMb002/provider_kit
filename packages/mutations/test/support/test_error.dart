/// An error with a readable name and value equality.
final class TestError implements Exception {
  const TestError(this.name);

  final String name;

  @override
  bool operator ==(Object other) => other is TestError && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'TestError($name)';
}
