/// ProviderKit is change_notifier_kit for apps that use the provider package.
///
/// It re-exports change_notifier_kit, so this one import gives the notifiers,
/// mutations, resources, and state widgets. `context.source<P>()` looks a
/// notifier provided with provider up for the state widgets. Import provider
/// itself for its widgets.
library;

export 'package:change_notifier_kit/change_notifier_kit.dart';

export 'src/provider_kit.dart';
export 'src/source_context.dart';
