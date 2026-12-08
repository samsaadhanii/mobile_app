// Copied from e_reader_from_start v2/lib/data/legacy_index.dart at e677954.
// Grouping of `slokas.json` / `analysis.json` rows.
import 'ids.dart';

typedef Row = Map<String, dynamic>;

// A chapter can appear under several spellings ("03" and "3"). Usually
// they hold different ślokas and are simply merged. When two spellings both
// have the same ślokam, the spelling that holds most of the chapter wins:
// in the live Gita, chapter "03" has 43 ślokas and a stray "3" row repeats
// 3.9 with its prose split instead of the verse.

/// Rows grouped as chapter → spelling → ślokam → rows.
Map<String, Map<String, Map<String, List<Row>>>> groupRows(List<Object?> json) {
  final out = <String, Map<String, Map<String, List<Row>>>>{};
  for (final r in json.whereType<Row>()) {
    final sloka = canonicalId(r['slokano']);
    if (sloka.isEmpty) continue;
    out
        .putIfAbsent(canonicalId(r['chaptno']), () => {})
        .putIfAbsent('${r['chaptno']}', () => {})
        .putIfAbsent(sloka, () => [])
        .add(r);
  }
  return out;
}

/// Merges a chapter's spellings; on a clash the larger spelling wins.
Map<String, List<Row>> mergeSpellings(
  Map<String, Map<String, List<Row>>> spellings,
) {
  final bySize = spellings.values.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  final merged = <String, List<Row>>{};
  for (final slokas in bySize) {
    for (final MapEntry(:key, :value) in slokas.entries) {
      merged.putIfAbsent(key, () => value);
    }
  }
  return merged;
}

/// Groups `analysis.json` rows by canonical chapter and ślokam.
Map<String, Map<String, List<Row>>> indexAnalysis(List<Object?> json) => {
      for (final MapEntry(key: chapter, value: spellings)
          in groupRows(json).entries)
        chapter: mergeSpellings(spellings),
    };
