/// Returns the ProviderKit-specific missing-dependency diagnostic.
String providerMultiStateMissingDependencyDiagnostic(String widgetName) {
  return '$widgetName requires at least one StateListenable dependency.\n\n'
      'Use `.watch` to observe a StateListenable, or use `of<T>()` '
      'inside the `listenables` callback to resolve a Provider-managed '
      'StateListenable and access it through `.watch`.';
}

/// Returns the ProviderKit-specific missing-dependency diagnostic for
/// multi-view-state widgets.
String providerMultiViewStateMissingDependencyDiagnostic(
  String widgetName,
) {
  return '$widgetName requires at least one ViewStateListenable dependency.\n\n'
      'Use `.watch` to observe a ViewStateListenable, or use `of<T>()` '
      'inside the `listenables` callback to resolve a Provider-managed '
      'ViewStateListenable and access it through `.watch`.';
}