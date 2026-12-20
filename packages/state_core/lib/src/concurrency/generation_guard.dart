import 'dart:async';

/// {@template state_core.generation_guard}
/// Tracks operation generations to identify stale asynchronous work.
///
/// Each call to [next] starts a new generation and returns its token. Capture
/// the token before asynchronous work, then check it with [isCurrent] before
/// applying a result. Starting a newer generation, or calling [invalidate],
/// makes every earlier token outdated.
///
/// ```dart
/// final GenerationGuard guard = GenerationGuard();
///
/// Future<void> load() async {
///   final int token = guard.next();
///
///   final List<Product> products = await fetchProducts();
///
///   if (!guard.isCurrent(token)) return;
///
///   apply(products);
/// }
/// ```
///
/// Outdated tokens never become current again.
///
/// Use [whenOutdated] to stop work, such as a network request, as soon as its
/// generation becomes outdated.
/// {@endtemplate}
final class GenerationGuard {
  int _generationToken = 0;

  /// Completes when the current generation becomes outdated.
  ///
  /// Created only when [whenOutdated] is first requested for a generation.
  Completer<void>? _currentOutdated;

  /// The current generation token.
  int get currentGenerationToken => _generationToken;

  /// Starts a new generation and returns its token.
  int next() {
    _advance();
    return _generationToken;
  }

  /// Whether [generationToken] belongs to the current generation.
  bool isCurrent(int generationToken) => generationToken == _generationToken;

  /// Makes the current generation outdated without starting a new one.
  void invalidate() => _advance();

  /// Completes when the generation of [generationToken] becomes outdated.
  ///
  /// Completes right away when it is already outdated, and never completes
  /// while it stays current. It never completes with an error.
  ///
  /// ```dart
  /// final int token = guard.next();
  ///
  /// guard.whenOutdated(token).then((void _) => request.cancel());
  /// ```
  Future<void> whenOutdated(int generationToken) {
    if (!isCurrent(generationToken)) return Future<void>.value();

    return (_currentOutdated ??= Completer<void>()).future;
  }

  void _advance() {
    _generationToken++;

    final Completer<void>? outdated = _currentOutdated;
    _currentOutdated = null;
    outdated?.complete();
  }
}
