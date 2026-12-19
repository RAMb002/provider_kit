/// {@template state_core.generation_guard}
/// Tracks operation generations to identify stale asynchronous work.
///
/// Each call to [next] starts a new generation and returns its token. Capture
/// the token before asynchronous work, then check it with [isCurrent] before
/// applying a result. Starting a newer generation, or calling [invalidate],
/// makes every earlier token outdated.
///
/// ```dart
/// final guard = GenerationGuard();
///
/// Future<void> load() async {
///   final token = guard.next();
///
///   final result = await fetch();
///
///   if (!guard.isCurrent(token)) return;
///
///   apply(result);
/// }
/// ```
///
/// Outdated tokens never become current again.
/// {@endtemplate}
final class GenerationGuard {
  int _generationToken = 0;

  /// The current generation token.
  int get currentGenerationToken => _generationToken;

  /// Starts a new generation and returns its token.
  int next() => ++_generationToken;

  /// Whether [generationToken] belongs to the current generation.
  bool isCurrent(int generationToken) => generationToken == _generationToken;

  /// Makes the current generation outdated without starting a new one.
  void invalidate() {
    _generationToken++;
  }
}
