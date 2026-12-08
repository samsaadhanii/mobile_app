// Makes the app's own copy of the Gītā (ARCHITECTURE.md D8) from the live
// e-reader files, keeping only what the engine reads. Run by hand, from the
// repository root, e.g. before a release; never by the app.
//   dart run tool/make_gita_asset.dart

import 'dart:convert';
import 'dart:io';

import 'package:mobile_app/engines/ereader/analysis_adapter.dart';
import 'package:mobile_app/engines/ereader/ereader_engine.dart';

const gita = 'श्रीमद्भगवद्गीता';
const slokaFields = ['chaptno', 'slokano', 'sparts'];

final client = HttpEreaderClient();

Future<String> fetch(List<String> path) async {
  final r = await client.get(path);
  if (r.statusCode != 200) {
    stderr.writeln('${path.join('/')}: HTTP ${r.statusCode}');
    exit(1);
  }
  return r.body;
}

/// One row to a line, so a later refresh reads as a diff.
String lines(Iterable<Object?> rows) =>
    '[\n${rows.map(jsonEncode).join(',\n')}\n]\n';

void write(String name, String contents, int before) {
  final file = File('$gitaAssetFolder/$name')..writeAsStringSync(contents);
  stdout.writeln('$name: $before bytes published, ${file.lengthSync()} kept');
}

Future<void> main() async {
  Directory(gitaAssetFolder).createSync(recursive: true);

  final books = await fetch([booksFile]);
  final entry = (jsonDecode(books) as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((b) => b['book'] == gita);
  write(gitaBookFile, '${jsonEncode(entry)}\n',
      utf8.encode(jsonEncode(entry)).length);

  for (final (name, fields) in [
    (slokasFile, slokaFields),
    (analysisFile, analysisFields),
  ]) {
    final body = await fetch([gita, name]);
    final rows = (jsonDecode(body) as List).cast<Map<String, dynamic>>();
    write(
      name,
      lines([
        for (final r in rows)
          {
            for (final k in fields)
              if (r.containsKey(k)) k: r[k],
          },
      ]),
      utf8.encode(body).length,
    );
  }
  exit(0);
}
