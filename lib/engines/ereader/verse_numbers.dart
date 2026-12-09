/// The verses one entry of `slokas.json` covers, read from its id (U40 5b).
library;

final _token = RegExp(r'(\d+|[abAB])');

/// The verse numbers of [id], in order; empty when it holds none.
///
/// A single digit, or a letter a or b, after a verse number with `_`, `.` or
/// nothing is a part (a half verse), not a verse. `-` between two verses
/// covers all from the first to the second; `_` or `.` lists both.
List<int> versesCovered(String id) {
  final verses = <int>{};
  int? last;
  var end = 0;
  var range = false;
  for (final m in _token.allMatches(id)) {
    final between = id.substring(end, m.start);
    end = m.end;
    range = range || between.contains('-');
    final text = m[0]!;
    final number = int.tryParse(text);
    final isPart = last != null &&
        !between.contains('-') &&
        (number == null || text.length == 1);
    if (isPart || number == null) continue;
    if (range && last != null && number > last) {
      for (var v = last + 1; v < number; v++) {
        verses.add(v);
      }
    }
    verses.add(number);
    last = number;
    range = false;
  }
  return verses.toList()..sort();
}
