/// An object that must be disposed when it's no longer needed.
abstract interface class Disposable {
  /// Releases what this object holds.
  void dispose();
}
