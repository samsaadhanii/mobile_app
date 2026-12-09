/// `analysis.json` rows of one verse, as sentences of words. Grouping into
/// sentences and the two orders follow e_reader_from_start
/// `v2/lib/data/models.dart` at e677954.
library;

import '../../domain/domain.dart';
import 'ids.dart';
import 'legacy_index.dart';
import 'tags.dart';
import 'text.dart';

/// The only fields of a row the engine reads (`tool/make_gita_asset.dart`
/// keeps these in the app's copy of the Gītā).
const analysisFields = [
  'chaptno',
  'slokano',
  'sentno',
  'anvaya_no',
  'poem',
  'word',
  'morph_in_context',
  'kaaraka_sambandha',
  'hindi_meaning',
];

final _position = RegExp(r'^\d+(\.\d+)*$');
final _hasLetter = RegExp(r'[A-Za-zऀ-ॿ]');

String? _positionOf(Object? raw) {
  final s = '${raw ?? ''}'.trim();
  return _position.hasMatch(s) ? s : null;
}

/// Several relations are separated by `;`, each `name,position`.
List<ReaderRelation> parseRelations(String raw) {
  final out = <ReaderRelation>[];
  for (final one in raw.split(';')) {
    final comma = one.lastIndexOf(',');
    final name = (comma < 0 ? one : one.substring(0, comma)).trim();
    if (!_hasLetter.hasMatch(name)) continue;
    final sanskritName = sanskritOrNull(name);
    out.add(ReaderRelation(
      name: sanskritName == null ? null : sanskritKeepingColons(name),
      code: sanskritName == null ? name : null,
      target: comma < 0 ? null : _positionOf(one.substring(comma + 1)),
    ));
  }
  return out;
}

ReaderWord _word(Row r) {
  final text = '${r['word'] ?? ''}'.trim();
  final tags = parseTags('${r['morph_in_context'] ?? ''}');
  final hindi = '${r['hindi_meaning'] ?? ''}'.replaceAll('_', ' ').trim();
  final supplied = text.startsWith('(') &&
      (text.endsWith(')') || text.endsWith(')-'));
  final compoundMember = text.endsWith('-') || text.endsWith('-)');
  final kinds = {for (final f in tags.features) f.kind};
  return ReaderWord(
    anvayaPosition: _positionOf(r['anvaya_no']),
    versePosition: _positionOf(r['poem']),
    text: sanskrit(text),
    supplied: supplied,
    headword: tags.headword,
    homonym: tags.homonym,
    dictionaryForm: tags.dictionaryForm,
    root: tags.root,
    prefix: tags.prefix,
    derived: tags.derived,
    dhatu: tags.dhatu,
    // A kṛt form is a participle, as in Analyse a word; a case alone makes a
    // noun (अहम् has no gender).
    wordClass: tags.finiteVerb
        ? WordClass.verb
        : kinds.contains(FeatureKind.krtPratyaya) && !compoundMember
            ? WordClass.participle
            : tags.indeclinable
                ? WordClass.indeclinable
                : compoundMember
                    ? WordClass.compoundMember
                    : kinds.contains(FeatureKind.vibhakti)
                        ? WordClass.noun
                        : WordClass.other,
    features: tags.features,
    relations: parseRelations('${r['kaaraka_sambandha'] ?? ''}'),
    hindiMeaning: hindi.isEmpty || hindi == '-' ? null : hindi,
  );
}

/// Sorted by [position], words without one last, otherwise in the file's
/// order (`List.sort` alone does not promise that).
List<ReaderWord> _ordered(
    List<ReaderWord> words, String? Function(ReaderWord) position) {
  final indexed = words.indexed.toList()
    ..sort((a, b) {
      final c = compareDotted(position(a.$2), position(b.$2));
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

ReaderVerseAnalysis analysisFromRows(List<Row> rows) {
  final bySentence = <String, List<ReaderWord>>{};
  for (final r in rows) {
    bySentence
        .putIfAbsent(canonicalId(r['sentno'] ?? '1'), () => [])
        .add(_word(r));
  }
  final numbers = bySentence.keys.toList()..sort(compareIds);
  return ReaderVerseAnalysis([
    for (final n in numbers)
      ReaderSentence(
        number: n,
        words: _ordered(bySentence[n]!, (w) => w.anvayaPosition),
        verseOrder: bySentence[n]!.every((w) => w.versePosition != null)
            ? _ordered(bySentence[n]!, (w) => w.versePosition)
            : null,
      ),
  ]);
}
