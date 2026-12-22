import 'package:change_notifier_kit_example/data/network_simulator.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:material_ui/material_ui.dart';

/// One page of the example app.
class ExampleEntry {
  const ExampleEntry({
    required this.title,
    required this.features,
    required this.icon,
    required this.builder,
    this.tip,
    this.conditions = const [],
  });

  final String title;

  /// The change_notifier_kit features the page shows.
  final String features;

  final IconData icon;

  /// What to try on the page.
  final String? tip;

  /// The network conditions the page's feature reacts to. Without any, the
  /// page has no Simulate menu.
  final List<NetworkCondition> conditions;

  final Widget Function(ShopApi api) builder;
}

/// A titled group of pages.
class ExampleSection {
  const ExampleSection(this.title, this.entries);

  final String title;
  final List<ExampleEntry> entries;
}
