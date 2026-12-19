
import 'package:change_notifier_kit/change_notifier_kit.dart' show StateListenable;

/// Selects a StateListenable from a provider.
typedef SelectStateListenable<P, T> = StateListenable<T> Function(P provider);
