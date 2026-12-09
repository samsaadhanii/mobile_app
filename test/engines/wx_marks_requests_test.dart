import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/app/app.dart';
import 'package:mobile_app/app/settings.dart';
import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/engines/common/input.dart';
import 'package:mobile_app/engines/heritage/client.dart' as h;
import 'package:mobile_app/engines/heritage/heritage_engine.dart';
import 'package:mobile_app/engines/samsaadhanii/client.dart' as s;
import 'package:mobile_app/engines/samsaadhanii/samsaadhanii_engine.dart';
import 'package:mobile_app/features/home/dhatu_index.dart';
import 'package:mobile_app/features/home/recent_inputs.dart';
import 'package:mobile_app/features/task_frame/engine_set.dart';
import 'package:mobile_app/sanskrit/wx_marks.dart';
import 'package:mobile_app/shared/data/word_lists.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every request and answers with nothing useful.
class _SamClient implements s.SamsaadhaniiClient {
  final asked = <Map<String, String>>[];

  @override
  Future<s.ClientResponse> get(
      String program, Map<String, String> query) async {
    asked.add(query);
    return const s.ClientResponse(200, '[]');
  }
}

class _HerClient implements h.HeritageClient {
  final asked = <Map<String, String>>[];

  @override
  Future<h.ClientResponse> get(Map<String, String> query) async {
    asked.add(query);
    return const h.ClientResponse(200, '{}');
  }
}

/// Gītā 17.23's first line, from the app's own copy.
SanskritText gita1723() {
  final rows =
      (jsonDecode(File('assets/ereader/gita/slokas.json').readAsStringSync())
              as List)
          .cast<Map<String, dynamic>>();
  final row = rows.firstWhere((r) =>
      int.parse('${r['chaptno']}') == 17 &&
      int.parse('${r['slokano']}'.trim()) == 23);
  final line = (row['sparts'] as List).cast<String>().first.split('\n').first;
  return SanskritText.from(line.trim(), Script.devanagari);
}

bool clean(Iterable<Map<String, String>> requests) =>
    requests.every((q) => q.values
        .every((v) => !v.contains(wxOm) && !v.contains(wxVowelAfterVirama)));

void main() {
  test('Gītā 17.23 does hold both marks in the app', () {
    expect(gita1723().wx, contains(wxOm));
    expect(SanskritText.from('नैर्ऋत', Script.devanagari).wx,
        contains(wxVowelAfterVirama));
  });

  test('cleanForServer sends ॐ as oM and drops the other mark', () {
    expect(cleanForServer(SanskritText.from('ॐ', Script.devanagari)), 'oM');
    expect(
        cleanForServer(SanskritText.from('नैर्ऋतघ्नम् ॐ', Script.devanagari)),
        'nErqwaGnam oM');
    expect(cleanForServer(gita1723()), startsWith('oM wawsaxiwi'));
  });

  test('no request of either engine carries a mark', () async {
    final sam = _SamClient(), her = _HerClient();
    final engines = [
      SamsaadhaniiEngine(client: sam),
      HeritageEngine(client: her),
    ];
    final text = gita1723();
    final rr = SanskritText.from('नैर्ऋत', Script.devanagari);
    for (final e in engines) {
      await e.analyseWord(text);
      await e.analyseWord(rr);
      await e.segment(text, analyse: false);
      await e.segment(rr, analyse: true);
      await e.likeliestReading(rr);
      await e.declineNoun(NounQuery(
          stem: rr,
          gender: FeatureValue.masculine,
          category: FeatureValue.plainNoun));
      await e.lookUp(text);
      await e.joinSandhi(text, rr);
    }
    expect(sam.asked, isNotEmpty);
    expect(her.asked, isNotEmpty);
    expect(clean(sam.asked), isTrue, reason: '${sam.asked}');
    expect(clean(her.asked), isTrue, reason: '${her.asked}');
    // ॐ is the one the servers were always sent as oM.
    expect(sam.asked.any((q) => q.values.any((v) => v.contains('oM'))), isTrue);
    expect(her.asked.any((q) => q.values.any((v) => v.contains('oM'))), isTrue);
  });

  testWidgets('ॐ typed in Devanagari into Analyse a word is sent as oM',
      (tester) async {
    final sam = _SamClient(), her = _HerClient();
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(
        {'settings.introSeen': introVersion});
    await tester.pumpWidget(SamApp(
      settings: await AppSettings.load(),
      recent: await RecentInputs.load(),
      engines: EngineSet({
        EngineId.samsaadhanii: SamsaadhaniiEngine(client: sam),
        EngineId.heritage: HeritageEngine(client: her),
      }),
      dhatuIndex: DhatuIndex.fromKeys(const []),
      dhatus: DhatuList.fromEntries(const []),
      prefixes: PrefixList.fromEntries(const []),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyse a word'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ॐ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(sam.asked.map((q) => q['morfword']), contains('oM'));
    expect(clean(sam.asked), isTrue);
    expect(clean(her.asked), isTrue);
  });
}
