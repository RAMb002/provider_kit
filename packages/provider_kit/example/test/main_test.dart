import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider_kit_example/app/example_entry.dart';
import 'package:provider_kit_example/app/example_sections.dart';
import 'package:provider_kit_example/main.dart' as app;

import 'helpers.dart';

void main() {
  testWidgets('every page disposes its notifiers when it closes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final List<String> lines = [];
    final DebugPrintCallback originalPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message!);

    app.main();
    await tester.pumpAndSettle();

    final Map<String, List<String>> linesOfPages = {};
    for (final ExampleSection section in exampleSections) {
      for (final ExampleEntry entry in section.entries) {
        lines.clear();
        await openExample(tester, entry.title);
        await finishRequest(tester);
        await tester.pageBack();
        await tester.pumpAndSettle();
        // The fake API may still be waiting.
        await tester.pump(const Duration(seconds: 10));
        linesOfPages[entry.title] = [...lines];
      }
    }
    // Flutter checks this before the tear-downs run.
    debugPrint = originalPrint;

    expect(linesOfPages, hasLength(10));
    linesOfPages.forEach((page, lines) {
      final List<String> created = _namesAfter('Created: ', lines);
      final List<String> disposed = _namesAfter('Disposed: ', lines);

      expect(created, isNotEmpty, reason: page);
      expect(disposed, unorderedEquals(created), reason: page);
    });
  });
}

/// The notifier names that follow [label] in [lines].
List<String> _namesAfter(String label, List<String> lines) {
  return [
    for (final String line in lines)
      if (line.contains(label)) line.split(label).last,
  ];
}
