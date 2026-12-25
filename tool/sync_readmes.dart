// Copies shared sections of package READMEs into the docs that reuse them.
//
// A package README marks a shareable section:
//
//   <!-- #region mutation-states -->
//   ...
//   <!-- #endregion -->
//
// Another package's README.md, or a Markdown file in its doc folder, reuses
// it:
//
//   <!-- #include mutations:mutation-states -->
//   <!-- #endinclude -->
//
// Running the tool replaces everything between the include markers with the
// section, and points its in-page links, such as `(#configuration)`, at the
// source package on pub.dev. It ends the section with a link to the heading
// above the region in the source README, such as
// "See [Mutation](https://pub.dev/packages/mutations#mutation) in the
// mutations documentation for details.".
//
// An include can replace a word of the section, also in its plural form:
//
//   <!-- #include state_widgets:state-widgets notifier=Cubit -->
//
// The name `root` stands for the README of the repository. Its sections are
// copied without the closing link:
//
//   <!-- #include root:contribute -->
//
//   dart run tool/sync_readmes.dart          Updates every include.
//   dart run tool/sync_readmes.dart --check  Fails when an include is stale.

import 'dart:io';

final RegExp _regionStart = RegExp(r'^<!-- #region ([\w-]+) -->$');
final RegExp _regionEnd = RegExp(r'^<!-- #endregion -->$');
final RegExp _includeStart = RegExp(
  r'^<!-- #include ([\w-]+):([\w-]+)(?: (\w+)=(\w+))? -->$',
);
final RegExp _includeEnd = RegExp(r'^<!-- #endinclude -->$');
final RegExp _anchorLink = RegExp(r'\]\(#([^)]+)\)');
final RegExp _relativeLink = RegExp(r'\]\((?!https?://|#|mailto:)([^)]+)\)');
final RegExp _heading = RegExp(r'^#{1,6} (.+)$');
final RegExp _fence = RegExp(r'^\s*(```|~~~)');

/// The name that stands for the README of the repository in an include.
const String _rootName = 'root';

const String _repositoryUrl = 'https://github.com/RAMb002/state_kit';

final Directory _root = File.fromUri(Platform.script).parent.parent;

void main(List<String> args) {
  final bool isCheck = args.contains('--check');
  final Directory packages = Directory('${_root.path}/packages');

  final List<String> stale = <String>[];
  for (final File file in _documents(packages)) {
    final String current = file.readAsStringSync().replaceAll('\r\n', '\n');
    final String synced = _sync(current, file, packages);
    if (synced == current) continue;

    stale.add(_relative(file));
    if (!isCheck) file.writeAsStringSync(synced);
  }

  if (stale.isEmpty) {
    stdout.writeln('All shared sections are up to date.');
  } else if (isCheck) {
    stderr.writeln('Stale shared sections in:');
    for (final String path in stale) {
      stderr.writeln('  $path');
    }
    stderr.writeln('Run `dart run tool/sync_readmes.dart` to update them.');
    exit(1);
  } else {
    stdout.writeln('Updated:');
    for (final String path in stale) {
      stdout.writeln('  $path');
    }
  }
}

/// The README.md and doc/*.md of every package.
Iterable<File> _documents(Directory packages) sync* {
  final List<Directory> packageDirectories =
      packages.listSync().whereType<Directory>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final Directory package in packageDirectories) {
    final File readme = File('${package.path}/README.md');
    if (readme.existsSync()) yield readme;

    final Directory doc = Directory('${package.path}/doc');
    if (!doc.existsSync()) continue;
    final List<File> docs =
        doc
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.md'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    yield* docs;
  }
}

/// [content] with every include replaced by the current source section.
String _sync(String content, File file, Directory packages) {
  final List<String> lines = content.split('\n');
  final List<String> output = <String>[];

  for (int index = 0; index < lines.length; index++) {
    final RegExpMatch? include = _includeStart.firstMatch(lines[index]);
    if (include == null) {
      if (_includeEnd.hasMatch(lines[index])) {
        _fail(file, index, '#endinclude without #include.');
      }
      output.add(lines[index]);
      continue;
    }

    final int end = lines.indexWhere(_includeEnd.hasMatch, index + 1);
    if (end == -1) _fail(file, index, '#include without #endinclude.');

    final String package = include.group(1)!;
    final String region = include.group(2)!;
    final String section = _section(packages, package, region, file, index);
    final String? word = include.group(3);
    output
      ..add(lines[index])
      ..add('')
      ..add(
        word == null
            ? section
            : _replaceWord(section, word, include.group(4)!, file, index),
      )
      ..add('')
      ..add(lines[end]);
    index = end;
  }

  return output.join('\n');
}

/// The [region] of [package]'s README, with in-page links pointing at it.
///
/// A region of a package ends with a link to the heading above it.
String _section(
  Directory packages,
  String package,
  String region,
  File includer,
  int includeLine,
) {
  final bool isRoot = package == _rootName;
  final File source = File(
    isRoot ? '${_root.path}/README.md' : '${packages.path}/$package/README.md',
  );
  if (!source.existsSync()) {
    _fail(includer, includeLine, 'No README for package "$package".');
  }

  final List<String> lines = source
      .readAsStringSync()
      .replaceAll('\r\n', '\n')
      .split('\n');
  final List<int> starts = <int>[
    for (int index = 0; index < lines.length; index++)
      if (_regionStart.firstMatch(lines[index])?.group(1) == region) index,
  ];
  if (starts.isEmpty) {
    _fail(
      includer,
      includeLine,
      'No region "$region" in ${_relative(source)}.',
    );
  }
  if (starts.length > 1) {
    _fail(source, starts[1], 'Region "$region" is declared twice.');
  }

  final int start = starts.single;
  final int end = lines.indexWhere(_regionEnd.hasMatch, start + 1);
  if (end == -1) _fail(source, start, '#region without #endregion.');

  final List<String> body = lines.sublist(start + 1, end);
  for (int index = 0; index < body.length; index++) {
    final String line = body[index];
    if (_regionStart.hasMatch(line) || _includeStart.hasMatch(line)) {
      _fail(source, start + 1 + index, 'Regions cannot nest or include.');
    }
    final RegExpMatch? relative = _relativeLink.firstMatch(line);
    if (relative != null) {
      _fail(
        source,
        start + 1 + index,
        'Relative link "${relative.group(1)}" in a shared region. '
        'Use an absolute URL.',
      );
    }
  }

  final String url = isRoot
      ? _repositoryUrl
      : 'https://pub.dev/packages/$package';
  final String text = body
      .join('\n')
      .trim()
      .replaceAllMapped(_anchorLink, (match) => ']($url#${match.group(1)})');
  if (isRoot) return text;

  final String? heading = _headingAbove(lines, start);
  if (heading == null) _fail(source, start, 'No heading above "$region".');
  return '$text\n\n'
      'See [$heading]($url#${_anchor(heading)}) in the $package documentation '
      'for details.';
}

/// [section] with [replacement] instead of [word], except in links.
String _replaceWord(
  String section,
  String word,
  String replacement,
  File includer,
  int includeLine,
) {
  final RegExp pattern = RegExp('(?<![\\w#/-])$word(?=s?(?![\\w/-]))');
  if (!pattern.hasMatch(section)) {
    _fail(includer, includeLine, 'The section has no word "$word".');
  }

  return section.replaceAll(pattern, replacement);
}

/// The text of the last heading before [line], outside code blocks, without
/// emoji.
String? _headingAbove(List<String> lines, int line) {
  String? heading;
  bool isInCode = false;
  for (int index = 0; index < line; index++) {
    if (_fence.hasMatch(lines[index])) {
      isInCode = !isInCode;
      continue;
    }
    final RegExpMatch? match = isInCode
        ? null
        : _heading.firstMatch(lines[index]);
    if (match != null) {
      heading = match.group(1)!.replaceAll(RegExp(r'[^\x00-\x7F]'), '').trim();
    }
  }
  return heading;
}

/// The anchor GitHub and pub.dev give a heading of [text].
String _anchor(String text) {
  return text
      .toLowerCase()
      .replaceAll(RegExp(r'[^\w\- ]'), '')
      .replaceAll(' ', '-');
}

Never _fail(File file, int line, String message) {
  stderr.writeln('${_relative(file)}:${line + 1}: $message');
  exit(1);
}

String _relative(File file) {
  return file.path.substring(_root.path.length + 1).replaceAll(r'\', '/');
}
