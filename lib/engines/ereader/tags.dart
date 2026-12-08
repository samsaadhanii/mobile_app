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
  'णिच्': FeatureValue.nic,
  'सन्': FeatureValue.san,
  'यङ्': FeatureValue.yan,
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
  for (var token in rest.split(_separators)) {
    token = token.trim();
    if (token.isEmpty || token == '-' || token == _krtKey) continue;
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
    if (keyed || _krtSuffixes.contains(token)) {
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

  return Tags(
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
