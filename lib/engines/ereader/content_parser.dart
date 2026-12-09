// Copied from e_reader_from_start v2/lib/data/content_source.dart at e677954
// (`parseCatalogue`, `indexSlokas`), giving this app's domain types.
import '../../domain/domain.dart';
import 'ids.dart';
import 'legacy_index.dart';
import 'text.dart';
import 'verse_numbers.dart';

/// A book of the catalogue, with the title of each part as published, which
/// is also the name of its folder on the server.
class CatalogueBook {
  final ReaderBook book;

  const CatalogueBook(this.book);

  /// Folder of a chapter's files: book / part / sub-part, skipping empty
  /// names; null for a chapter the book does not have.
  List<String>? folderOf(ReaderChapterRef ref) {
    if (ref.bookId != book.id) return null;
    if (ref.part < 1 || ref.part > book.parts.length) return null;
    final part = book.parts[ref.part - 1];
    if (ref.subPart < 1 || ref.subPart > part.subParts.length) return null;
    return [
      book.title.published,
      part.title.published,
      part.subParts[ref.subPart - 1].title.published,
    ].where((p) => p.isNotEmpty).toList();
  }
}

List<Object?> _asList(Object? json) => json is List ? json : const [];

ReaderTitle _title(Object? raw) {
  final published = (raw ?? '').toString().trim();
  return ReaderTitle(published, sanskritOrNull(published));
}

/// Builds the catalogue from `books.json`, merging chapter ids that differ
/// only in padding ("03" / "3") and sorting them numerically.
List<CatalogueBook> parseCatalogue(List<Object?> json) {
  final usedIds = <String>{};
  final books = <CatalogueBook>[];
  for (final b in json.whereType<Map<String, dynamic>>()) {
    final title = _title(b['book']);
    if (title.isEmpty) continue;
    var id = slugify(title.published);
    if (id.isEmpty) id = 'book';
    final base = id;
    for (var n = 2; !usedIds.add(id); n++) {
      id = '$base-$n';
    }
    books.add(
      CatalogueBook(ReaderBook(
        id: id,
        title: title,
        parts: [
          for (final (vi, v)
              in _asList(b['part1']).whereType<Map<String, dynamic>>().indexed)
            ReaderPart(_title(v['part']), [
              for (final (si, s) in _asList(v['part2'])
                  .whereType<Map<String, dynamic>>()
                  .indexed)
                ReaderSubPart(
                  _title(s['part']),
                  _chapters(id, vi + 1, si + 1, _asList(s['chapters'])),
                ),
            ]),
        ],
      )),
    );
  }
  return books;
}

List<ReaderChapterRef> _chapters(
  String bookId,
  int part,
  int subPart,
  List<Object?> raw,
) {
  final ids = <String>{
    for (final r in raw)
      if (r != null && r.toString().trim().isNotEmpty) canonicalId(r),
  }.toList()
    ..sort(compareIds);
  return [
    for (final id in ids)
      ReaderChapterRef(
          bookId: bookId, part: part, subPart: subPart, chapter: id),
  ];
}

/// Groups `slokas.json` rows by canonical chapter, sorted by ślokam number.
Map<String, List<ReaderVerse>> indexSlokas(List<Object?> json) => {
      for (final MapEntry(key: chapter, value: spellings)
          in groupRows(json).entries)
        chapter: [
          for (final MapEntry(key: number, value: rows)
              in mergeSpellings(spellings).entries)
            _verse(number, rows.last),
        ]..sort((a, b) => compareIds(a.number, b.number)),
    };

/// A field name the exporter once left inside the text itself
/// ("spart1 : अथैतद्...", live Gītā 12.11).
final _fieldLabel = RegExp(r'^spart\d*\s*:\s*');

/// A verse row's lines as published, trimmed; a line break inside one starts
/// a new line.
List<String> publishedLines(Row r) {
  final parts = r['sparts'] is List
      ? _asList(r['sparts']).map((e) => '$e')
      : '${r['spart'] ?? ''}'.split('#');
  return [
    for (final part in parts)
      for (final line in part.split('\n'))
        if (line.trim().replaceFirst(_fieldLabel, '').isNotEmpty)
          line.trim().replaceFirst(_fieldLabel, ''),
  ];
}

ReaderVerse _verse(String number, Row r) => ReaderVerse(
      number: number,
      label: '${r['slokano']}'.trim(),
      covers: versesCovered(number),
      lines: [for (final l in publishedLines(r)) sanskrit(l)],
    );
