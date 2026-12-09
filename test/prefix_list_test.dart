import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/shared/data/word_lists.dart';

void main() {
  final entries = [
    for (final e
        in (jsonDecode(File('assets/prefix_list.json').readAsStringSync())
                as List)
            .cast<Map<String, dynamic>>())
      ListEntry.fromJson(e),
  ];
  final list = PrefixList.fromEntries(entries);

  test('the prefixes the generator accepts and the server list lacks (U42)',
      () {
    for (final key in ['awi', 'para_Af', 'uw_Af', 'namas', 'wiras', 'Srax', 'anwar']) {
      expect(list.entryFor(key), isNotNull, reason: key);
    }
    expect(list.entryFor('awi')!.dev, 'अति');
    expect(entries.map((e) => e.wx).toSet().length, entries.length);
  });

  test('आ is the list\'s आङ्', () {
    expect(list.keyFor('A'), 'Af');
    expect(list.keyFor('Af'), 'Af');
    expect(list.keyFor('ux'), 'uw');
    expect(list.keyFor('ux_A'), 'uw_Af');
    expect(list.keyFor('A_gam'), isNull);
    expect(list.keyFor('nowhere'), isNull);
    expect(list.entryFor('A')!.dev, 'आङ्');
  });
}
