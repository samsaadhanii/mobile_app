// Copied from e_reader_from_start v2/lib/core/ids.dart at e677954.
// Changed here: [compareIds] orders combined and divided verse ids
// ("004-006", "030_1") by their numbers; the original put every id that is
// not a plain number after all that are.

/// Canonical form of a chapter or ślokam id.
///
/// The source files spell the same id several ways ("01", "1", "  041"),
/// so all comparisons go through this: numeric ids lose padding and
/// whitespace, anything else is trimmed.
String canonicalId(Object? raw) {
  final s = (raw ?? '').toString().trim();
  final n = int.tryParse(s);
  return n?.toString() ?? s;
}

final _digitRuns = RegExp(r'\d+');
final _startsWithDigit = RegExp(r'^\d');

/// Orders ids that begin with a number by the numbers in them, one after the
/// other ("3" < "004-006" < "7" < "030_1" < "030_2"); the rest come last,
/// as text.
int compareIds(String a, String b) {
  final na = _startsWithDigit.hasMatch(a), nb = _startsWithDigit.hasMatch(b);
  if (na != nb) return na ? -1 : 1;
  if (!na) return a.compareTo(b);
  final pa = [for (final m in _digitRuns.allMatches(a)) int.parse(m[0]!)];
  final pb = [for (final m in _digitRuns.allMatches(b)) int.parse(m[0]!)];
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final c = pa[i].compareTo(pb[i]);
    if (c != 0) return c;
  }
  final c = pa.length.compareTo(pb.length);
  return c != 0 ? c : a.compareTo(b);
}

/// Compares dotted positions such as "3.1" and "12.2" part by part.
/// Missing or non-numeric values sort last.
int compareDotted(String? a, String? b) {
  final pa = _dottedParts(a), pb = _dottedParts(b);
  if (pa == null && pb == null) return 0;
  if (pa == null) return 1;
  if (pb == null) return -1;
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final c = pa[i].compareTo(pb[i]);
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}

List<int>? _dottedParts(String? s) {
  if (s == null || s.trim().isEmpty) return null;
  final parts = s.trim().split('.').map(int.tryParse).toList();
  if (parts.any((p) => p == null)) return null;
  return parts.cast<int>();
}

/// ASCII, URL-safe slug for a (possibly Devanagari) title.
/// "श्रीमद्भगवद्गीता" → "shrimadbhagavadgita", "1000 Sentences" → "1000-sentences".
String slugify(String title) {
  final latin = _looseLatin(title).toLowerCase();
  return latin
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

const _vowels = {
  'अ': 'a', 'आ': 'a', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u', //
  'ऋ': 'ri', 'ॠ': 'ri', 'ऌ': 'li', 'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au',
};

const _consonants = {
  'क': 'k', 'ख': 'kh', 'ग': 'g', 'घ': 'gh', 'ङ': 'n', //
  'च': 'c', 'छ': 'ch', 'ज': 'j', 'झ': 'jh', 'ञ': 'n',
  'ट': 't', 'ठ': 'th', 'ड': 'd', 'ढ': 'dh', 'ण': 'n',
  'त': 't', 'थ': 'th', 'द': 'd', 'ध': 'dh', 'न': 'n',
  'प': 'p', 'फ': 'ph', 'ब': 'b', 'भ': 'bh', 'म': 'm',
  'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'ळ': 'l',
  'श': 'sh', 'ष': 'sh', 'स': 's', 'ह': 'h',
};

const _matras = {
  'ा': 'a', 'ि': 'i', 'ी': 'i', 'ु': 'u', 'ू': 'u', 'ृ': 'ri', 'ॄ': 'ri', //
  'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au',
};

const _signs = {'ं': 'm', 'ँ': 'n', 'ः': 'h', 'ऽ': '', '।': ' ', '॥': ' '};
const _virama = '्';

/// Loose Devanagari → ASCII, good enough for slugs only (the app's own
/// transliteration is in `sanskrit/`). Other characters pass through.
String _looseLatin(String text) {
  // Code points, not grapheme clusters: a cluster joins a consonant and its
  // vowel sign, which the tables above handle as separate characters.
  final chars = text.runes.map(String.fromCharCode).toList();
  final out = StringBuffer();
  for (var i = 0; i < chars.length; i++) {
    final ch = chars[i];
    final base = _consonants[ch];
    if (base != null) {
      out.write(base);
      final next = i + 1 < chars.length ? chars[i + 1] : null;
      if (next == _virama) {
        i++;
      } else if (next != null && _matras.containsKey(next)) {
        out.write(_matras[next]);
        i++;
      } else {
        out.write('a');
      }
      continue;
    }
    final digit = ch.codeUnitAt(0) - 0x0966;
    if (ch.length == 1 && digit >= 0 && digit <= 9) {
      out.write(digit);
      continue;
    }
    out.write(_vowels[ch] ?? _matras[ch] ?? _signs[ch] ?? ch);
  }
  return out.toString();
}
