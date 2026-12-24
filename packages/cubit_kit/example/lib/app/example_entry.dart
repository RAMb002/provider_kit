import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:material_ui/material_ui.dart';

/// One page of the example app.
class ExampleEntry {
  const ExampleEntry({
    required this.title,
    required this.features,
    required this.icon,
    required this.page,
    this.tip,
    this.conditions = const [],
  });

  final String title;

  /// The cubit_kit features the page shows.
  final String features;

  final IconData icon;

  /// What to try on the page.
  final String? tip;

  /// The network conditions the page's feature reacts to. Without any, the
  /// page has no Simulate menu.
  final List<NetworkCondition> conditions;

  final Widget page;
}

/// A titled group of pages.
class ExampleSection {
  const ExampleSection(this.title, this.entries);

  final String title;
  final List<ExampleEntry> entries;
}
