// Checks that what the app shows is what the e-reader publishes, book by book,
// without anyone having to read Sanskrit. Every book is read through the
// engine (the Gītā from the app's own copy) and compared with the server's
// files, which are grouped and ordered here on their own, not by the engine.
// Run by hand from the repository root; never by the app.
//   dart run tool/check_ereader_books.dart
// Exits with 1 when anything differs, so it can be rerun after a data release.
//
// Not counted as differences, as they do not change what is read: digits
// written 1 or १, zero-width characters, and spaces at the ends.

import 'dart:convert';
import 'dart:io';

import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/engines/ereader/content_parser.dart';
import 'package:mobile_app/engines/ereader/ereader_engine.dart';

typedef Json = Map<String, dynamic>;

/// Keeps each file, so the comparison reads exactly what the engine read.
class KeepingClient implements EreaderClient {
  final _inner = HttpEreaderClient();
  final files = <String, ClientResponse>{};

  @override
  Future<ClientResponse> get(List<String> path) async =>
      files[path.join('/')] ??= await _inner.get(path);

  Future<List<Json>> rows(List<String> path) async {
    final r = await get(path);
    if (r.statusCode != 200) {
      stderr.writeln('${path.join('/')}: HTTP ${r.statusCode}');
      exit(2);
    }
    return (jsonDecode(r.body) as List).cast<Json>();
  }
}

const _digits = '०१२३४५६७८९';

String normal(String s) => s
    .replaceAll(RegExp('[​‌‍]'), '')
    .replaceAllMapped(RegExp('[0-9]'), (m) => _digits[int.parse(m[0]!)])
    .trim();

String shown(SanskritText t) => normal(t.display(Script.devanagari));

String canon(Object? raw) {
  final s = '${raw ?? ''}'.trim();
  return int.tryParse(s)?.toString() ?? s;
}

/// chapter → verse → rows; of a chapter's spellings the one with the most
/// verses wins a clash.
Map<String, Map<String, List<Json>>> group(List<Json> rows) {
  final spellings = <String, Map<String, Map<String, List<Json>>>>{};
  for (final r in rows) {
    if (canon(r['slokano']).isEmpty) continue;
    spellings
        .putIfAbsent(canon(r['chaptno']), () => {})
        .putIfAbsent('${r['chaptno']}', () => {})
        .putIfAbsent(canon(r['slokano']), () => [])
        .add(r);
  }
  return {
    for (final c in spellings.entries)
      c.key: {
        for (final verses in c.value.values.toList()
          ..sort((a, b) => a.length.compareTo(b.length)))
          ...verses,
      },
  };
}

List<int> position(Object? raw) {
  final s = '${raw ?? ''}'.trim();
  return RegExp(r'^\d+(\.\d+)*$').hasMatch(s)
      ? s.split('.').map(int.parse).toList()
      : [1 << 30];
}

/// Rows by sentence number, then anvaya position, then the file's order.
List<Json> inOrder(List<Json> rows) {
  final indexed = rows.indexed.toList()
    ..sort((a, b) {
      final pa = [
        int.tryParse('${a.$2['sentno'] ?? 1}'.trim()) ?? 1 << 30,
        ...position(a.$2['anvaya_no']),
      ];
      final pb = [
        int.tryParse('${b.$2['sentno'] ?? 1}'.trim()) ?? 1 << 30,
        ...position(b.$2['anvaya_no']),
      ];
      for (var i = 0; i < pa.length && i < pb.length; i++) {
        if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
      }
      return pa.length != pb.length
          ? pa.length.compareTo(pb.length)
          : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

T found<T>(Outcome<T> o, String what) {
  if (o is Found<T>) return o.value;
  stderr.writeln('$what: $o');
  exit(2);
}

Future<void> main() async {
  final client = KeepingClient();
  final engine = EreaderEngine(
    client: client,
    bundled: (name) => File('$gitaAssetFolder/$name').readAsString(),
  );
  final gita = found(await engine.bundledBook(), 'bundled book');
  final books = [gita, ...found(await engine.serverBooks(), 'books.json')];
  final catalogue = parseCatalogue(await client.rows([booksFile]));
  var allDifferences = 0;

  for (final book in books) {
    final entry = catalogue.firstWhere((b) => b.book.id == book.id);
    final differences = <String>[];
    final unmapped = <String, int>{};
    var chapters = 0, verses = 0, analysed = 0;
    var words = 0, supplied = 0, missingTargets = 0;

    if (entry.book != book) {
      differences.add('the list of parts and chapters is not the server\'s');
    }

    // Folder by folder, so that each file is checked against its chapters.
    for (final part in book.parts) {
      for (final sub in part.subParts) {
        if (sub.chapters.isEmpty) continue;
        final folder = entry.folderOf(sub.chapters.first)!;
        final verseRows =
            group(await client.rows([...folder, slokasFile]));
        final wordRows =
            group(await client.rows([...folder, analysisFile]));
        final listed = {for (final c in sub.chapters) c.chapter};
        for (final c in verseRows.keys.where((c) => !listed.contains(c))) {
          differences.add('chapter $c has verses but is not in books.json');
        }

        for (final chapter in sub.chapters) {
          chapters++;
          final published = verseRows[chapter.chapter] ?? {};
          final outcome = await engine.verses(chapter);
          final list = outcome is Found<List<ReaderVerse>>
              ? outcome.value
              : <ReaderVerse>[];
          final at = [
            ...folder.skip(1),
            'chapter ${chapter.chapter}',
          ].join(' ');
          if (list.length != published.length) {
            differences.add(
                '$at: ${published.length} verses published, ${list.length} read');
          }

          for (final verse in list) {
            verses++;
            final where = '$at verse ${verse.label}';
            final row = published[verse.number]?.last;
            if (row == null) {
              differences.add('$where: not in slokas.json');
              continue;
            }
            final theirs = publishedLines(row).map(normal).toList();
            final ours = verse.lines.map(shown).toList();
            if (theirs.join('\n') != ours.join('\n')) {
              differences.add('$where: lines differ\n'
                  '      published ${jsonEncode(theirs)}\n'
                  '      shown     ${jsonEncode(ours)}');
            }

            final analysis = found(
                await engine.analysis(chapter.verse(verse.number)), where);
            final rows = inOrder(wordRows[chapter.chapter]?[verse.number] ?? []);
            final mine = [for (final s in analysis.sentences) ...s.words];
            if (mine.isNotEmpty) analysed++;
            words += mine.length;
            if (mine.length != rows.length) {
              differences.add(
                  '$where: ${rows.length} words published, ${mine.length} read');
            } else {
              for (var i = 0; i < rows.length; i++) {
                final p = normal('${rows[i]['word'] ?? ''}');
                if (p != shown(mine[i].text)) {
                  differences.add('$where: word ${i + 1} published '
                      '"$p", shown "${shown(mine[i].text)}"');
                }
              }
            }
            for (final sentence in analysis.sentences) {
              final positions = {
                for (final w in sentence.words) w.anvayaPosition,
              };
              for (final w in sentence.words) {
                if (w.supplied) supplied++;
                if (w.relations.any((r) =>
                    r.target != null && !positions.contains(r.target))) {
                  missingTargets++;
                }
                for (final f in w.features) {
                  if (f.kind != FeatureKind.unknown) continue;
                  unmapped[f.original] = (unmapped[f.original] ?? 0) + 1;
                }
              }
            }
          }
        }
      }
    }

    allDifferences += differences.length;
    stdout.writeln('\n== ${book.title.published} (${book.id})'
        '${book == gita ? ' [from the app\'s copy]' : ''}');
    stdout.writeln('chapters $chapters, verses $verses, '
        'with analysis $analysed, words $words, supplied $supplied, '
        'words pointing to a missing word $missingTargets');
    final tags = unmapped.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    stdout.writeln('tags not mapped: ${tags.length} kinds, '
        '${tags.fold(0, (n, e) => n + e.value)} times');
    if (tags.isNotEmpty) {
      stdout.writeln(
          '  ${tags.map((e) => '${e.key} ×${e.value}').join(' | ')}');
    }
    stdout.writeln('differences: ${differences.length}');
    for (final d in differences) {
      stdout.writeln('  $d');
    }
  }

  stdout.writeln('\n${books.length} books, $allDifferences differences');
  exit(allDifferences == 0 ? 0 : 1);
}
