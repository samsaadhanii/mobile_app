/// Parses `morph_in_context`, e.g. `क्षेत्र{नपुं;7;एक}`,
/// `कृ3{कर्तरि;लङ्;प्र;बहु;आत्मनेपदी;तनादिः}`, `च{अव्य}`. Not Samsaadhanii's
/// `{key:value}` format: the values are bare and their order varies, so each
/// is recognised by itself.
library;

import '../../domain/domain.dart';
import 'text.dart';

class Tags {
  final SanskritText? headword;
  final int? homonym;

  /// As on [ReaderWord].
  final SanskritText? dictionaryForm;
  final SanskritText? root;
  final String? prefix;
  final bool derived;
  final ReaderDhatu? dhatu;
  final List<Feature> features;

  /// A lakāra of its own, as a finite verb has (not the one inside a kṛt
  /// suffix such as `शतृ_लट्`).
  final bool finiteVerb;
  final bool indeclinable;

  /// The values kept as plain text, as published.
  final List<String> unmapped;

  const Tags({
    this.headword,
    this.homonym,
    this.dictionaryForm,
    this.root,
    this.prefix,
    this.derived = false,
    this.dhatu,
    this.features = const [],
    this.finiteVerb = false,
    this.indeclinable = false,
    this.unmapped = const [],
  });
}

const _lakaras = {
  'लट्': FeatureValue.lat,
  'लिट्': FeatureValue.lit,
  'लुट्': FeatureValue.lut,
  'लृट्': FeatureValue.lrt,
  'लेट्': FeatureValue.let,
  'लोट्': FeatureValue.lot,
  'लङ्': FeatureValue.lan,
  'विधिलिङ्': FeatureValue.vidhiling,
  'आशीर्लिङ्': FeatureValue.ashirling,
  'लुङ्': FeatureValue.lun,
  'लृङ्': FeatureValue.lrn,
};

const _values = <String, FeatureValue>{
  'पुं': FeatureValue.masculine,
  'स्त्री': FeatureValue.feminine,
  'नपुं': FeatureValue.neuter,
  '1': FeatureValue.nominative,
  '2': FeatureValue.accusative,
  '3': FeatureValue.instrumental,
  '4': FeatureValue.dative,
  '5': FeatureValue.ablative,
  '6': FeatureValue.genitive,
  '7': FeatureValue.locative,
  '8': FeatureValue.vocative,
  'एक': FeatureValue.singular,
  'द्वि': FeatureValue.dual,
  'बहु': FeatureValue.plural,
  'प्र': FeatureValue.third,
  'म': FeatureValue.second,
  'उ': FeatureValue.first,
  ..._lakaras,
  'परस्मैपदी': FeatureValue.parasmaipada,
  'आत्मनेपदी': FeatureValue.atmanepada,
  'आत्मनैपदी': FeatureValue.atmanepada,
  'कर्तरि': FeatureValue.kartari,
  'कर्मणि': FeatureValue.karmani,
  'भावे': FeatureValue.bhave,
  'भ्वादिः': FeatureValue.bhvadi,
  'अदादिः': FeatureValue.adadi,
  'जुहोत्यादिः': FeatureValue.juhotyadi,
  'दिवादिः': FeatureValue.divadi,
  'स्वादिः': FeatureValue.svadi,
  'तुदादिः': FeatureValue.tudadi,
  'रुधादिः': FeatureValue.rudhadi,
  'तनादिः': FeatureValue.tanadi,
  'क्र्यादिः': FeatureValue.kryadi,
  'चुरादिः': FeatureValue.curadi,
  // The same classes written without the visarga.
  'भ्वादि': FeatureValue.bhvadi,
  'अदादि': FeatureValue.adadi,
  'जुहोत्यादि': FeatureValue.juhotyadi,
  'दिवादि': FeatureValue.divadi,
  'स्वादि': FeatureValue.svadi,
  'तुदादि': FeatureValue.tudadi,
  'रुधादि': FeatureValue.rudhadi,
  'तनादि': FeatureValue.tanadi,
  'क्र्यादि': FeatureValue.kryadi,
  'चुरादि': FeatureValue.curadi,
  'णिच्': FeatureValue.nic,
  'णिजन्त': FeatureValue.nic,
  'सन्': FeatureValue.san,
  'सन्नन्त': FeatureValue.san,
  'यङ्': FeatureValue.yan,
  'यङन्त': FeatureValue.yan,
  'सर्वनाम': FeatureValue.sarvanama,
  'सर्व': FeatureValue.sarvanama,
  'संख्या': FeatureValue.sankhya,
  'सङ्ख्या': FeatureValue.sankhya,
  'संख्येय': FeatureValue.sankhyeya,
  'पूरण': FeatureValue.purana,
};

/// The kṛt suffixes recognised on their own; after `कृत्_प्रत्ययः:` any value
/// is a suffix.
const _krtSuffixes = {
  'क्त', 'क्तवतु', 'क्त्वा', 'ल्यप्', 'तुमुन्', 'शतृ', 'शानच्', 'तव्यत्', //
  'अनीयर्', 'यत्', 'ण्यत्', 'क्यप्', 'घञ्', 'ल्युट्', 'ण्वुल्', 'तृच्', //
  'क्तिन्', 'क्वसु', 'कानच्',
};

const _krtKey = 'कृत्_प्रत्ययः';

/// The three padas a root can have; the third is not a pada of a form.
const _padas = {'परस्मैपदी', 'आत्मनेपदी', 'आत्मनैपदी', _ubhayapada};
const _ubhayapada = 'उभयपदी';

/// Written for a derived root without being one of the mapped values.
const _otherDerived = {'णिचि', 'यङ्लुगन्त', 'नामधातु'};

/// A root segment that is a suffix deriving a new root from the one before.
const _sanadiSegments = {
  'णिच्': FeatureValue.nic,
  'णिच': FeatureValue.nic,
  'सन्': FeatureValue.san,
  'यङ्': FeatureValue.yan,
};

bool _isGana(String token) => _values[token]?.kind == FeatureKind.gana;

/// A root carries its homonym number: `अद्2`, `सम्_कृ3`.
final _rootToken = RegExp(r'^[ऀ-ॣ_]*[ऀ-ॣ][0-9०-९]+$');
final _parenthesised = RegExp(r'\(([^(){}]*)\)');

/// `अव्य`, and the two misspellings of it in the live data.
const _indeclinable = {'अव्य', 'अव्य्', 'अव्य़'};

final _separators = RegExp(r'[{}();,\[\]]');
final _homonymDigits = RegExp(r'(?<=[ऀ-ॣ])[0-9०-९]+');
final _leadingNoise = RegExp(r'^[?/\s]+');

Tags parseTags(String raw) {
  var text = raw.trim();
  if (text.isEmpty || text == '-') return const Tags();
  // A supplied word's analysis is bracketed as a whole.
  if (text.startsWith('(') && text.endsWith(')')) {
    text = text.substring(1, text.length - 1);
  }
  text = text.replaceFirst(_leadingNoise, '');

  // `/` separates other readings of the word: the first is read, the rest are
  // kept as published.
  final readings = [
    for (final r in text.split('/'))
      if (r.trim().isNotEmpty) r.trim(),
  ];
  if (readings.isEmpty) return const Tags();
  final reading = readings.first;

  final open = reading.indexOf(RegExp(r'[{(]'));
  final head = (open < 0 ? reading : reading.substring(0, open)).trim();
  final digits = _homonymDigits.firstMatch(head)?[0];
  final headword =
      head.isEmpty ? null : sanskrit(head.replaceAll(_homonymDigits, ''));

  final features = <Feature>[];
  final unmapped = <String>[];
  var finiteVerb = false;
  var indeclinable = false;

  void add(Feature f) {
    if (!features.contains(f)) features.add(f);
  }

  void plain(String value) {
    unmapped.add(value);
    add(Feature(FeatureKind.unknown, FeatureValue.unknown, value,
        text: sanskritOrNull(value)));
  }

  void krt(String suffix) => add(Feature(
      FeatureKind.krtPratyaya, FeatureValue.openClass, suffix,
      text: sanskrit(suffix)));

  final rest = open < 0 ? '' : reading.substring(open);
  final tokens = [
    for (final t in rest.split(_separators))
      if (t.trim().isNotEmpty) t.trim(),
  ];

  // `(अद्2;तृच्;अदादिः)`: a root, a kṛt suffix and a gaṇa, whichever the
  // suffix is.
  final suffixesByPlace = <String>{
    for (final group in _parenthesised.allMatches(rest))
      if (group[1]!.split(';').map((t) => t.trim()).toList()
          case [final root, final suffix, final gana]
          when _rootToken.hasMatch(root) &&
              _isGana(gana) &&
              !_values.containsKey(suffix))
        suffix,
  };

  // The dhātupāṭha form stands between the pada and the gaṇa.
  var formAt = -1;
  for (var i = 1; i + 1 < tokens.length; i++) {
    if (_padas.contains(tokens[i - 1]) &&
        _isGana(tokens[i + 1]) &&
        !_values.containsKey(tokens[i])) {
      formAt = i;
      break;
    }
  }

  for (var (i, token) in tokens.indexed) {
    if (i == formAt || token == '-' || token == _krtKey) continue;
    if (token == _ubhayapada) continue;
    // A root inside the brackets (`जन्2`, `प्र_दिह्1`) is the word's root, read
    // below; it is not an unknown tag.
    if (_rootToken.hasMatch(token)) continue;
    if (_indeclinable.contains(token)) {
      indeclinable = true;
      continue;
    }
    final keyed = token.startsWith('$_krtKey:');
    if (keyed) token = token.substring(_krtKey.length + 1).trim();

    // "शतृ_लट्": the suffix, and the lakāra it belongs to.
    final cut = token.lastIndexOf('_');
    final tail = cut < 0 ? null : _lakaras[token.substring(cut + 1)];
    if (tail != null && (keyed || _krtSuffixes.contains(token.substring(0, cut)))) {
      krt(token.substring(0, cut));
      add(Feature(FeatureKind.lakara, tail, token.substring(cut + 1)));
      continue;
    }
    if (keyed ||
        _krtSuffixes.contains(token) ||
        suffixesByPlace.contains(token)) {
      if (token.isNotEmpty) krt(token);
      continue;
    }
    final value = _values[token];
    if (value == null) {
      plain(token);
      continue;
    }
    if (value.kind == FeatureKind.lakara) finiteVerb = true;
    add(Feature(value.kind, value, token));
  }
  for (final other in readings.skip(1)) {
    plain(other);
  }

  final isKrt = features.any((f) => f.kind == FeatureKind.krtPratyaya);
  final source = finiteVerb
      ? head
      : isKrt
          ? _rootSource(head, rest, tokens)
          : null;
  final split = source == null ? null : _splitRoot(source);
  for (final value in split?.sanadis ?? const <String>[]) {
    final mapped = _sanadiSegments[value]!;
    if (!features.any((f) => f.value == mapped)) {
      add(Feature(FeatureKind.sanadi, mapped, value));
    }
  }

  SanskritText? published(bool Function(String) test) {
    final found = tokens.where(test).firstOrNull;
    return found == null ? null : sanskrit(found);
  }

  final dhatu = ReaderDhatu(
    form: formAt < 0 ? null : sanskrit(tokens[formAt]),
    gana: published(_isGana),
    pada: published(_padas.contains),
  );

  return Tags(
    // A tag with no headword, or only a suffix for one, names no root.
    dictionaryForm: split != null && source == head ? split.root : headword,
    root: split?.root,
    prefix: split?.prefix,
    derived: features.any((f) => f.kind == FeatureKind.sanadi) ||
        tokens.any(_otherDerived.contains),
    dhatu: dhatu == const ReaderDhatu() ? null : dhatu,
    headword: headword,
    homonym: digits == null
        ? null
        : int.tryParse(sanskrit(digits).wx),
    features: features,
    finiteVerb: finiteVerb,
    indeclinable: indeclinable,
    unmapped: unmapped,
  );
}

/// Where a kṛt form's root is written: the headword when it is itself a root,
/// else a value of the tags; null when neither can be told.
String? _rootSource(String head, String rest, List<String> tokens) {
  if (head.isEmpty) return null;
  if (_homonymDigits.hasMatch(head)) return head;
  for (final t in tokens) {
    if (_rootToken.hasMatch(t)) return t;
  }
  for (final group in _parenthesised.allMatches(rest)) {
    final parts = [for (final t in group[1]!.split(';')) t.trim()];
    if (parts.length > 1 &&
        !_values.containsKey(parts.first) &&
        !_krtSuffixes.contains(parts.first) &&
        parts.skip(1).any(_krtSuffixes.contains)) {
      return parts.first;
    }
  }
  // `वृ{अनीयर्;वृञ्;स्वादिः;...}`: the suffix first and a gaṇa after it.
  final first = tokens
      .where((t) => !_indeclinable.contains(t) && _values[t] == null)
      .firstOrNull;
  return first != null &&
          _krtSuffixes.contains(first) &&
          tokens.any(_isGana)
      ? head
      : null;
}

/// `सम्_आङ्_गम्1_णिच्`: the prefixes, the root, the sanādi suffixes.
({SanskritText root, String? prefix, List<String> sanadis})? _splitRoot(
    String source) {
  final segments = [
    for (final s in source.replaceAll(_homonymDigits, '').split('_'))
      if (s.trim().isNotEmpty) s.trim(),
  ];
  final sanadis = <String>[];
  while (segments.isNotEmpty && _sanadiSegments.containsKey(segments.last)) {
    sanadis.add(segments.removeLast());
  }
  if (segments.isEmpty) return null;
  final prefixes = segments.sublist(0, segments.length - 1);
  return (
    root: sanskrit(segments.last),
    prefix: prefixes.isEmpty
        ? null
        : prefixes.map((p) => sanskrit(p).wx).join('_'),
    sanadis: sanadis,
  );
}
