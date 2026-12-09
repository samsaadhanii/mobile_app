import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/app/app.dart';
import 'package:mobile_app/app/engine_identity.dart' show contrastRatio;
import 'package:mobile_app/app/settings.dart';
import 'package:mobile_app/app/word_class_colours.dart';
import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/engines/ereader/analysis_adapter.dart';
import 'package:mobile_app/engines/ereader/ereader_engine.dart';
import 'package:mobile_app/engines/ereader/tags.dart';
import 'package:mobile_app/engines/ereader/verse_numbers.dart';
import 'package:mobile_app/features/analyse_word/analyse_word_screen.dart';
import 'package:mobile_app/features/dictionary/dictionary_screen.dart';
import 'package:mobile_app/features/home/dhatu_index.dart';
import 'package:mobile_app/features/home/recent_inputs.dart';
import 'package:mobile_app/features/krt_forms/krt_forms_screen.dart';
import 'package:mobile_app/features/noun_forms/noun_forms_screen.dart';
import 'package:mobile_app/features/reader/chapter_screen.dart';
import 'package:mobile_app/features/reader/reader_labels.dart';
import 'package:mobile_app/features/reader/verse_screen.dart';
import 'package:mobile_app/features/reader/word_views.dart';
import 'package:mobile_app/features/task_frame/engine_set.dart';
import 'package:mobile_app/features/verb_forms/verb_forms_screen.dart';
import 'package:mobile_app/shared/data/word_lists.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_engine.dart';
import '../fakes/fake_reader.dart';
import '../support/roboto.dart';

/// A word as `analysis.json` gives it, read by the engine's own adapter.
Map<String, dynamic> row(String word, String morph,
        {int at = 1,
        String? poem,
        String sentence = '1',
        String relation = '-',
        String hindi = '-'}) =>
    {
      'sentno': sentence,
      'anvaya_no': '$at.1',
      'poem': poem ?? '-',
      'word': word,
      'morph_in_context': morph,
      'kaaraka_sambandha': relation,
      'hindi_meaning': hindi,
    };

ReaderWord word(Map<String, dynamic> r) =>
    analysisFromRows([r]).sentences.single.words.single;

/// The Gītā's first two chapters and the words of its first verse, as the
/// app carries them.
late Map<ReaderChapterRef, List<ReaderVerse>> gita;
late ReaderVerseAnalysis firstVerse;
final one = gitaBook.parts.first.subParts.first.chapters.first;
final two = gitaBook.parts.first.subParts.first.chapters.last;

Future<AppSettings> pump(
  WidgetTester tester,
  FakeReader reader, {
  required Widget Function() screen,
  Map<String, Object> stored = const {},
  Size size = const Size(800, 3000),
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  SharedPreferences.setMockInitialValues({
    'settings.introSeen': introVersion,
    'settings.labelLanguage': 'english',
    ...stored,
  });
  final settings = await AppSettings.load();
  await tester.pumpWidget(SamApp(
    settings: settings,
    recent: await RecentInputs.load(),
    reader: reader,
    engines: EngineSet({
      EngineId.samsaadhanii: FakeEngine(tasks: Task.values.toSet()),
    }),
    dhatuIndex: DhatuIndex.fromKeys(const []),
    dhatus: DhatuList.fromEntries([
      ListEntry('RWA1_RWA_BvAxiH_gawinivqwwO', 'ष्था', 'ṣṭhā'),
      ListEntry('paw1_pawLz_BvAxiH_gawO', 'पत्', 'pat'),
      ListEntry('kq1_kqF_BvAxiH_karaNe', 'कृ', 'kṛ'),
      ListEntry('kq3_dukqF_wanAxiH_karaNe', 'कृ', 'kṛ'),
    ]),
    prefixes: PrefixList.fromEntries([ListEntry('ava', 'अव', 'ava')]),
  ));
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .push(MaterialPageRoute<void>(builder: (_) => screen()));
  await tester.pumpAndSettle();
  return settings;
}

VerseScreen verseOf(ReaderBook book, {ReaderChapterRef? chapter, String? n}) =>
    VerseScreen(
      bookTitle: book.title.published,
      chapter: chapter ?? book.parts.first.subParts.first.chapters.first,
      verse: n ?? '1',
    );

/// A one-verse online book holding [rows].
Future<void> pumpWords(WidgetTester tester, List<Map<String, dynamic>> rows,
    {ReaderBook? book, Map<String, Object> stored = const {}}) async {
  final of = book ?? newBook;
  final chapter = of.parts.first.subParts.first.chapters.first;
  await pump(
    tester,
    FakeReader(
        books: [of], analyses: {chapter.verse('1'): analysisFromRows(rows)}),
    screen: () => verseOf(of),
    stored: stored,
  );
}

Finder chips() => find.byType(WordChip);

List<String> chipTexts(WidgetTester tester) => [
      for (final c in tester.widgetList<WordChip>(chips()))
        c.word.text.display(Script.devanagari),
    ];

Future<void> openSheet(WidgetTester tester, [int chip = 0]) async {
  await tester.tap(chips().at(chip));
  await tester.pumpAndSettle();
}

List<String> actions(WidgetTester tester) => [
      for (final label in ['Analyse', 'Dictionary', 'All forms'])
        if (find.widgetWithText(FilledButton, label).evaluate().isNotEmpty)
          label,
    ];

Future<void> choose(WidgetTester tester, String action) async {
  await tester.tap(find.widgetWithText(FilledButton, action));
  await tester.pumpAndSettle();
}

String deva(SanskritText? t) => t!.display(Script.devanagari);

void main() {
  setUpAll(() async {
    final engine = EreaderEngine(
      client: HttpEreaderClient(),
      bundled: (name) => File('$gitaAssetFolder/$name').readAsString(),
    );
    final book = (await engine.bundledBook() as Found<ReaderBook>).value;
    gita = {
      for (final c in book.parts.first.subParts.first.chapters)
        c: (await engine.verses(c) as Found<List<ReaderVerse>>).value,
    };
    firstVerse = (await engine.analysis(one.verse('1'))
            as Found<ReaderVerseAnalysis>)
        .value;
  });

  group('verse numbers', () {
    test('what an entry covers', () {
      expect(versesCovered('1'), [1]);
      expect(versesCovered('004-006'), [4, 5, 6]);
      expect(versesCovered('042_043_044'), [42, 43, 44]);
      expect(versesCovered('027_2-028_1'), [27, 28]);
      expect(versesCovered('036_037_1'), [36, 37]);
      expect(versesCovered('019_3-21_1'), [19, 20, 21]);
      expect(versesCovered('104.2_105.1'), [104, 105]);
      for (final half in ['030_1', '019.1', '052a', '008A']) {
        expect(versesCovered(half), hasLength(1), reason: half);
      }
      expect(versesCovered('MAHE'), isEmpty);
    });

    test('the Gītā in the app has its 700 verses, none missing', () {
      final counts = [
        for (final verses in gita.values)
          verseCount(verses, sentences: false),
      ];
      expect(counts, [
        47, 72, 43, 42, 29, 47, 30, 28, 34, //
        42, 55, 20, 34, 27, 20, 24, 28, 78,
      ]);
      for (final (i, verses) in gita.values.indexed) {
        expect({for (final v in verses) ...v.covers},
            {for (var n = 1; n <= counts[i]; n++) n},
            reason: 'chapter ${i + 1}');
      }
    });

    test('a verse in two halves counts once; sentences count entries', () {
      final verses = [
        verse('030_1', 'क', covers: [30]),
        verse('030_2', 'ख', covers: [30]),
        verse('x', 'ग'),
      ];
      expect(verseCount(verses, sentences: false), 2);
      expect(verseCount(verses, sentences: true), 3);
    });
  });

  test('what each book calls its chapters', () {
    String name(String book, {String section = '', LabelLanguage? language}) =>
        chapterLabel(
          ReaderChapterRef(bookId: book, part: 1, subPart: 1, chapter: '3'),
          section: section,
          language: language ?? LabelLanguage.english,
          display: Script.devanagari,
        );
    expect(name('raghuvamsham'), 'Sarga 3');
    expect(name('sundarakandam', language: LabelLanguage.sanskrit), 'सर्गः ३');
    expect(name('veda'), 'Sūkta 3');
    expect(name('veda', language: LabelLanguage.sanskrit), 'सूक्तम् ३');
    expect(name('upanishad', section: 'कठोपनिषद्'), 'Vallī 3');
    expect(name('upanishad', section: 'केनोपनिषत्'), 'Khaṇḍa 3');
    expect(name('upanishad', section: 'ईशावास्योपनिषद्'), 'Chapter 3');
    expect(name('mahabharatam'), 'Chapter 3');
    final verses = [for (var n = 11; n <= 20; n++) verse('$n', 'क')];
    expect(
        verseRangeLabel(verses,
            language: LabelLanguage.english, display: Script.devanagari),
        'Verses 11–20');
    expect(
        verseRangeLabel(verses,
            language: LabelLanguage.sanskrit, display: Script.devanagari),
        'श्लोकाः ११–२०');
  });

  group('tags', () {
    test('a prefixed root, and a causative', () {
      final prefixed = parseTags('सम्_आङ्_गम्1{कर्तरि;लट्;प्र;एक}');
      expect(deva(prefixed.root), 'गम्');
      expect(prefixed.prefix, 'sam_Af');
      expect(deva(prefixed.dictionaryForm), 'गम्');
      expect(prefixed.derived, isFalse);

      for (final raw in [
        'पत्1_णिच्{कर्तरि;लट्;प्र;एक}',
        'ष्था1{णिजन्त;कर्तरि;लट्;उ;एक}',
        'तापित{पुं;1;एक(तप्1;णिच्;क्त;भ्वादिः)}',
      ]) {
        expect(parseTags(raw).derived, isTrue, reason: raw);
      }
      expect(deva(parseTags('पत्1_णिच्{कर्तरि;लट्;प्र;एक}').root), 'पत्');
    });

    test('where a kṛt form says its root', () {
      for (final (raw, root, lookUp) in [
        ('अत्तृ{पुं;1;एक(अद्2;तृच्;अदादिः)}', 'अद्', 'अत्तृ'),
        ('विधेय{पुं;1;एक(वि_धा;यत्)}', 'धा', 'विधेय'),
        ('हवन{हु1;ल्युट्;जुहोत्यादिः}', 'हु', 'हवन'),
        ('गम्1{अव्य;क्त्वा;भ्वादिः}', 'गम्', 'गम्'),
        ('वि_शिष्{घञ्;शिषँ;चुरादिः}', 'शिष्', 'शिष्'),
      ]) {
        final tags = parseTags(raw);
        expect(deva(tags.root), root, reason: raw);
        expect(deva(tags.dictionaryForm), lookUp, reason: raw);
      }
      expect(parseTags('दर्शित{क्तवतु;पुं;1;एक}').root, isNull);
    });

    test('a verb tag without a root to read does not fail the verse', () {
      for (final raw in [
        '{कर्तरि;लट्;प्र;एक}',
        'णिच्{कर्तरि;लट्;प्र;एक}',
        '_{कर्तरि;लट्;प्र;एक}',
        '{क्त;वृषुँ;भ्वादिः}',
      ]) {
        expect(parseTags(raw).root, isNull, reason: raw);
      }
    });

    test('a compound noun keeps its headword whole', () {
      final tags = parseTags('इन्द्रिय_अर्थ{पुं;1;एक}');
      expect(tags.root, isNull);
      expect(deva(tags.dictionaryForm), 'इन्द्रिय_अर्थ');
    });

    test('the dhātupāṭha form, gaṇa and pada', () {
      final tags = parseTags('अस्2{कर्तरि;लट्;उ;एक;परस्मैपदी;असँ;अदादिः}');
      expect(deva(tags.dhatu!.form), 'असँ');
      expect(deva(tags.dhatu!.gana), 'अदादिः');
      expect(deva(tags.dhatu!.pada), 'परस्मैपदी');
      expect(tags.unmapped, isEmpty);
      // Not between a pada and a gaṇa: left as an unmapped value.
      final other = parseTags('वृ{अनीयर्;वृञ्;स्वादिः}');
      expect(other.dhatu!.form, isNull);
      expect(other.unmapped, ['वृञ्']);
    });

    test('a case without a gender is a noun; a kṛt form a participle', () {
      expect(word(row('अहम्', 'अस्मद्{1;एक}')).wordClass, WordClass.noun);
      expect(word(row('हत्वा', 'हन्1{अव्य;क्त्वा;अदादिः}')).wordClass,
          WordClass.participle);
      expect(
          word(row('युक्तः', 'युक्त{पुं;1;एक(युज्1;क्त;रुधादिः)}')).wordClass,
          WordClass.participle);
    });
  });

  testWidgets('Gītā 1.1 in both orders', (tester) async {
    await pump(
      tester,
      FakeReader(chapters: gita, analyses: {one.verse('1'): firstVerse}),
      screen: () => verseOf(gitaBook),
    );
    expect(find.text('Bhagavad Gītā'), findsOneWidget);
    expect(find.text('1.1'), findsOneWidget);
    expect(find.textContaining('धर्मक्षेत्रे'), findsWidgets);
    expect(find.text('From the Samsaadhanii e-reader'), findsOneWidget);

    List<String> of(List<ReaderWord> words) =>
        [for (final w in words) deva(w.text)];
    final prose = of([for (final s in firstVerse.sentences) ...s.words]);
    final inVerse =
        of([for (final s in firstVerse.sentences) ...s.verseOrder!]);
    expect(chipTexts(tester), prose);
    await tester.tap(find.text('Pada-ccheda'));
    await tester.pumpAndSettle();
    expect(chipTexts(tester), inVerse);
    expect(inVerse, isNot(prose));
  });

  testWidgets('each sentence is on a line of its own', (tester) async {
    await pumpWords(tester, [
      row('रामः', 'राम{पुं;1;एक}', poem: '1.1'),
      row('सीता', 'सीता{स्त्री;1;एक}', poem: '2.1', sentence: '2'),
    ]);
    expect(find.byKey(const Key('sentence-0')), findsOneWidget);
    expect(
        tester.getTopLeft(find.byKey(const Key('sentence-1'))).dy,
        greaterThan(
            tester.getBottomLeft(find.byKey(const Key('sentence-0'))).dy));
  });

  testWidgets('a row: tags, relation, Hindi in Devanagari; dyotaka greyed',
      (tester) async {
    await pumpWords(tester, [
      row('रामः', 'राम{पुं;1;एक}',
          relation: 'कर्ता,2.1', hindi: 'राम_ने'),
      row('अगच्छत्', 'गम्1{कर्तरि;लङ्;प्र;एक}', at: 2),
      row('एव', 'एव{अव्य}', at: 3, relation: 'अवधारणद्योतकः,1.1'),
    ], stored: {'settings.displayScript': 'iast'});
    expect(find.text('kartā → agacchat'), findsOneWidget);
    expect(find.text('राम ने'), findsOneWidget);
    expect(find.text('masculine'), findsOneWidget);
    expect(find.text('nominative'), findsOneWidget);
    Color? colour(String text) =>
        tester.widget<Text>(find.text(text)).style!.color;
    final scheme = Theme.of(tester.element(chips().first)).colorScheme;
    expect(colour('avadhāraṇadyotakaḥ → rāmaḥ'), readerGrey(scheme));
    expect(colour('kartā → agacchat'), scheme.onSurface);
    expect(contrastRatio(readerGrey(scheme), scheme.surfaceContainerLow),
        greaterThanOrEqualTo(4.5));
  });

  testWidgets('अहम् is marked as a noun and a kṛt form as a participle',
      (tester) async {
    await pumpWords(tester, [
      row('अहम्', 'अस्मद्{1;एक}'),
      row('हत्वा', 'हन्1{अव्य;क्त्वा;अदादिः}', at: 2),
    ]);
    expect([for (final c in tester.widgetList<WordChip>(chips())) c.word.wordClass],
        [WordClass.noun, WordClass.participle]);
    final scheme = Theme.of(tester.element(chips().first)).colorScheme;
    final marks = tester.widgetList<Container>(find.byKey(const Key('class-mark')));
    expect([for (final m in marks) (m.decoration! as BoxDecoration).color], [
      wordClassColour(WordClass.noun, scheme),
      wordClassColour(WordClass.participle, scheme),
    ]);
  });

  testWidgets("a noun's sheet opens the three tools with its own input",
      (tester) async {
    await pumpWords(tester, [row('रामेण', 'राम{पुं;3;एक}')]);
    await openSheet(tester);
    expect(actions(tester), ['Analyse', 'Dictionary', 'All forms']);
    await choose(tester, 'Analyse');
    expect(
        tester.widget<AnalyseWordScreen>(find.byType(AnalyseWordScreen))
            .initialInput,
        'रामेण');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openSheet(tester);
    await choose(tester, 'Dictionary');
    expect(
        tester.widget<DictionaryScreen>(find.byType(DictionaryScreen))
            .initialInput,
        'राम');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openSheet(tester);
    await choose(tester, 'All forms');
    final forms =
        tester.widget<NounFormsScreen>(find.byType(NounFormsScreen));
    expect(forms.initialInput, 'राम');
    expect(forms.initialGender, FeatureValue.masculine);
  });

  testWidgets('Analyse gets the display script where it can be read back',
      (tester) async {
    await pumpWords(
        tester,
        [row('रामेण', 'राम{पुं;3;एक}'), row('अथ', 'अथ{अव्य}', at: 2)],
        stored: {'settings.displayScript': 'iast'});
    Future<String> analysed(int chip) async {
      await openSheet(tester, chip);
      await choose(tester, 'Analyse');
      final input = tester
          .widget<AnalyseWordScreen>(find.byType(AnalyseWordScreen))
          .initialInput;
      await tester.pageBack();
      await tester.pumpAndSettle();
      return input;
    }

    // "rāmeṇa" is clearly IAST; "atha" would be taken for WX.
    expect(await analysed(0), 'rāmeṇa');
    expect(await analysed(1), 'अथ');
  });

  testWidgets('a compound member offers the dictionary only', (tester) async {
    await pumpWords(tester, [row('धर्म-', '-')]);
    await openSheet(tester);
    expect(actions(tester), ['Dictionary']);
    await choose(tester, 'Dictionary');
    expect(
        tester.widget<DictionaryScreen>(find.byType(DictionaryScreen))
            .initialInput,
        'धर्म');
  });

  testWidgets('a prefixed root: the root alone, the prefix for its forms',
      (tester) async {
    await pumpWords(tester, [
      row('अवतिष्ठते', 'अव_ष्था1{कर्तरि;लट्;प्र;एक;आत्मनेपदी;भ्वादिः}'),
    ]);
    await openSheet(tester);
    await choose(tester, 'All forms');
    final forms =
        tester.widget<VerbFormsScreen>(find.byType(VerbFormsScreen));
    expect(forms.initialInput, 'RWA1_RWA_BvAxiH_gawinivqwwO');
    expect(forms.initialPrefix, 'ava');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openSheet(tester);
    await choose(tester, 'Dictionary');
    expect(
        tester.widget<DictionaryScreen>(find.byType(DictionaryScreen))
            .initialInput,
        'ष्था');
  });

  testWidgets('a participle opens the kṛt forms of its root', (tester) async {
    await pumpWords(
        tester, [row('पतितः', 'पतित{पुं;1;एक(पत्1;क्त;भ्वादिः)}')]);
    await openSheet(tester);
    await choose(tester, 'All forms');
    expect(
        tester.widget<KrtFormsScreen>(find.byType(KrtFormsScreen)).initialInput,
        'paw1_pawLz_BvAxiH_gawO');
  });

  testWidgets('All forms opens the dhātu of the published class',
      (tester) async {
    await pumpWords(tester, [
      row('करोति', 'कृ3{कर्तरि;लट्;प्र;एक;परस्मैपदी;तनादिः}'),
      row('करोमि', 'कृ{कर्तरि;लट्;उ;एक}', at: 2),
    ]);
    Future<String> opened(int chip) async {
      await openSheet(tester, chip);
      await choose(tester, 'All forms');
      final input = tester
          .widget<VerbFormsScreen>(find.byType(VerbFormsScreen))
          .initialInput;
      await tester.pageBack();
      await tester.pumpAndSettle();
      return input;
    }

    expect(await opened(0), 'kq3_dukqF_wanAxiH_karaNe');
    // Nothing to choose by: the root, as Analyse a word passes it.
    expect(await opened(1), 'कृ');
  });

  testWidgets('a causative opens Verb forms in the ṇijanta voice',
      (tester) async {
    await pumpWords(tester, [row('पातयति', 'पत्_णिच्{कर्तरि;लट्;प्र;एक}')]);
    await openSheet(tester);
    expect(actions(tester), ['Analyse', 'Dictionary', 'All forms']);
    await choose(tester, 'All forms');
    final screen = tester.widget<VerbFormsScreen>(find.byType(VerbFormsScreen));
    // No gaṇa published: the root, as Analyse a word passes it.
    expect(screen.initialInput, 'पत्');
    expect(screen.initialPrayoga, VerbPrayoga.nijanta);
  });

  testWidgets('an ordinary verb opens in the active', (tester) async {
    await pumpWords(tester, [row('पतति', 'पत्1{कर्तरि;लट्;प्र;एक}')]);
    await openSheet(tester);
    await choose(tester, 'All forms');
    expect(
        tester
            .widget<VerbFormsScreen>(find.byType(VerbFormsScreen))
            .initialPrayoga,
        VerbPrayoga.kartari);
  });

  testWidgets('a root inside the brackets is the root: line, prefix, no tag',
      (tester) async {
    await pumpWords(tester, [
      row('सञ्जनयन्', 'सञ्जनयत्{पुं;1;एक(जन्2;शतृ_लट्;दिवादिः)}'),
      row('प्रदिग्धान्', 'प्रदिग्ध{पुं;2;बहु(अव_दिह्1;क्त;अदादिः)}', at: 2),
    ]);
    await openSheet(tester);
    expect(tester.widget<Text>(find.byKey(const Key('dhatu-line'))).data,
        'Root जन् · दिवादिः');
    expect(find.text('Other tags'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await openSheet(tester, 1);
    expect(find.text('Other tags'), findsNothing);
    await choose(tester, 'All forms');
    final screen = tester.widget<KrtFormsScreen>(find.byType(KrtFormsScreen));
    expect(screen.initialPrefix, 'ava');
  });

  testWidgets('a desiderative, and an unknown prefix, offer no All forms',
      (tester) async {
    await pumpWords(tester, [
      row('पिपतिषति', 'पत्_सन्{कर्तरि;लट्;प्र;एक}'),
      row('नमस्करोति', 'नमस्_कृ3{कर्तरि;लट्;प्र;एक}', at: 2),
    ]);
    await openSheet(tester);
    expect(actions(tester), ['Analyse', 'Dictionary']);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await openSheet(tester, 1);
    expect(actions(tester), ['Analyse', 'Dictionary']);
  });

  testWidgets('a compound headword offers neither tool, and names its parts',
      (tester) async {
    await pumpWords(tester, [
      row('इन्द्रियार्थान्', 'इन्द्रिय_अर्थ{पुं;2;बहु}'),
      row('रामः', 'राम{पुं;1;एक}', at: 2),
    ]);
    await openSheet(tester);
    expect(actions(tester), ['Analyse']);
    expect(tester.widget<Text>(find.byKey(const Key('compound-line'))).data,
        'A compound of इन्द्रिय and अर्थ');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await openSheet(tester, 1);
    expect(find.byKey(const Key('compound-line')), findsNothing);
    expect(actions(tester), ['Analyse', 'Dictionary', 'All forms']);
  });

  testWidgets(
      'a verb with no dhātupāṭha line: grammar on the rows, root line on the sheet',
      (tester) async {
    await pumpWords(tester, [
      row('क्रीड', 'क्रीड्1{कर्तरि;लोट्;म;एक;परस्मैपदी;भ्वादिः}'),
      row('करोति', 'कृ3{कर्तरि;लट्;प्र;एक;परस्मैपदी;तनादिः}', at: 2),
    ]);
    for (final tag in ['भ्वादिः', 'परस्मैपदी', 'तनादिः']) {
      expect(find.text(tag), findsNothing, reason: 'row tag $tag');
    }
    await openSheet(tester);
    expect(tester.widget<Text>(find.byKey(const Key('dhatu-line'))).data,
        'Root क्रीड् · भ्वादिः · परस्मैपदी');
  });

  testWidgets("the sheet's root line and other tags", (tester) async {
    await pumpWords(tester, [
      row('अस्मि', 'अस्2{कर्तरि;लट्;उ;एक;परस्मैपदी;असँ;अदादिः}'),
      row('वातः', 'वात(वा1;क्त;ध्;अदादिः)', at: 2),
    ]);
    await openSheet(tester);
    expect(tester.widget<Text>(find.byKey(const Key('dhatu-line'))).data,
        'Root असँ · अदादिः · परस्मैपदी');
    expect(find.text('Other tags'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await openSheet(tester, 1);
    expect(find.text('Other tags'), findsOneWidget);
    expect(find.text('ध्'), findsOneWidget);
  });

  testWidgets('the root line in Sanskrit labels', (tester) async {
    await pumpWords(tester,
        [row('अस्मि', 'अस्2{कर्तरि;लट्;उ;एक;परस्मैपदी;असँ;अदादिः}')],
        stored: {'settings.labelLanguage': 'sanskrit'});
    expect(find.text('अन्वयः'), findsNothing);
    await openSheet(tester);
    expect(tester.widget<Text>(find.byKey(const Key('dhatu-line'))).data,
        'धातुः असँ · अदादिः · परस्मैपदी');
  });

  testWidgets('sentences: no switch, supplied words said so, own number',
      (tester) async {
    final chapter = sentencesBook.parts.first.subParts.first.chapters.first;
    await pump(
      tester,
      FakeReader(chapters: {
        chapter: [verse('999', 'क्रीड')],
      }, analyses: {
        chapter.verse('999'): analysisFromRows([
          row('(त्वम्)', '(युष्मद्{1;एक})'),
          row('क्रीड', 'क्रीड्1{कर्तरि;लोट्;म;एक}', at: 2),
        ]),
      }),
      screen: () => verseOf(sentencesBook, n: '999'),
    );
    expect(find.text('1000 Sentences ·\u00A0999'), findsOneWidget);
    expect(find.byType(SegmentedButton<bool>), findsNothing);
    final scheme = Theme.of(tester.element(chips().first)).colorScheme;
    expect(
        tester.widget<Text>(find.descendant(
            of: chips().first, matching: find.text('(त्वम्)'))).data,
        isNotNull);
    expect(
        tester
            .widget<OutlinedButton>(find.descendant(
                of: chips().first, matching: find.byType(OutlinedButton)))
            .style!
            .foregroundColor!
            .resolve({}),
        readerGrey(scheme));
    await openSheet(tester);
    expect(find.text('Not in the sentence; supplied by the e-reader.'),
        findsOneWidget);
  });

  testWidgets('a verse without analysis says so', (tester) async {
    await pump(tester, FakeReader(), screen: () => verseOf(newBook));
    expect(find.text('No word analysis for this verse yet.'), findsOneWidget);
    expect(find.text('धर्मक्षेत्रे १'), findsOneWidget);
    expect(find.byType(WordChip), findsNothing);
  });

  testWidgets('swipes and arrows go verse by verse, across a chapter end',
      (tester) async {
    final settings = await pump(tester, FakeReader(chapters: gita),
        screen: () => verseOf(gitaBook));

    Future<void> swipe(double dx) async {
      await tester.fling(find.byKey(const Key('verse-lines')),
          Offset(dx, 0), 1000);
      await tester.pumpAndSettle();
    }

    for (final reference in ['1.2', '1.3', '1.4-6', '1.7']) {
      await swipe(-300);
      expect(find.text(reference), findsOneWidget);
    }
    expect(settings.lastReading!.verse, '7');
    await swipe(300);
    expect(find.text('1.4-6'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).first).push(
        MaterialPageRoute<void>(
            builder: (_) =>
                verseOf(gitaBook, n: gita[one]!.last.number)));
    await tester.pumpAndSettle();
    await swipe(-300);
    expect(find.text('2.1'), findsOneWidget);
    expect(settings.lastReading!.chapter, two);
    await tester.tap(find.byTooltip('Previous verse'));
    await tester.pumpAndSettle();
    expect(find.text('1.47'), findsOneWidget);
    await tester.tap(find.byTooltip('Next verse'));
    await tester.pumpAndSettle();
    expect(find.text('2.1'), findsOneWidget);
  });

  testWidgets('there is nothing before the first verse', (tester) async {
    await pump(tester, FakeReader(chapters: gita),
        screen: () => verseOf(gitaBook));
    expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(
                IconButton, Icons.chevron_left))
            .onPressed,
        isNull);
  });

  testWidgets('an online book out of reach, then Retry', (tester) async {
    final reader = FakeReader(offline: true);
    await pump(tester, reader, screen: () => verseOf(newBook));
    expect(find.text("Can't reach the e-reader."), findsOneWidget);
    reader.offline = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('1.1'), findsOneWidget);
    expect(find.text('धर्मक्षेत्रे १'), findsOneWidget);
  });

  testWidgets('a group of verses is named by them', (tester) async {
    final groups = book('sanksheparamayanam', 'सङ्क्षेपरामायणम्', {
      ('बालकाण्ड', 'सर्ग-1'): ['2'],
    });
    final chapter = groups.parts.first.subParts.first.chapters.first;
    await pump(
      tester,
      FakeReader(chapters: {
        chapter: [for (var n = 11; n <= 20; n++) verse('$n', 'क')],
      }),
      screen: () => ChapterScreen(
          bookTitle: groups.title.published, chapter: chapter),
    );
    expect(find.text('Verses 11–20'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the top bar can be read, ${brightness.name}', (tester) async {
      for (final screen in <Widget Function()>[
        () => ChapterScreen(
            bookTitle: gitaBook.title.published, chapter: one),
        () => verseOf(gitaBook),
      ]) {
        await pump(tester, FakeReader(),
            screen: screen, brightness: brightness);
        final bar = find.byType(AppBar).last;
        final theme = Theme.of(tester.element(bar));
        final background =
            theme.appBarTheme.backgroundColor ?? theme.colorScheme.primary;
        final texts = tester.widgetList<RichText>(
            find.descendant(of: bar, matching: find.byType(RichText)));
        expect(texts, isNotEmpty);
        for (final t in texts) {
          expect(contrastRatio(t.text.style!.color!, background),
              greaterThanOrEqualTo(4.5),
              reason: t.text.toPlainText());
        }
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets('no book name breaks inside a word at 360 dp and Larger',
      (tester) async {
    expect(await loadRoboto(), isTrue);
    final all = [
      for (final title in [
        '1000 Sentences', 'अष्टाङ्गहृदयम्', 'उपनिषद्', 'चरकसंहिता', //
        'महाभारतम्', 'रघुवंशम्', 'लीलावती', 'वेद', 'सङ्क्षेपरामायणम्',
        'सुन्दरकाण्डम्',
      ])
        book(title, title, const {}),
    ];
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'settings.introSeen': introVersion,
      'settings.textSize': 'larger',
    });
    await tester.pumpWidget(SamApp(
      settings: await AppSettings.load(),
      recent: await RecentInputs.load(),
      reader: FakeReader(books: all),
      dhatuIndex: DhatuIndex.fromKeys(const []),
      dhatus: DhatuList.fromEntries(const []),
      prefixes: PrefixList.fromEntries(const []),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Read')));
    await tester.pumpAndSettle();
    expect(find.text('Saṅkṣepa Rāmāyaṇa'), findsOneWidget);

    var checked = 0;
    final titles = find.descendant(
        of: find.byType(Card), matching: find.byType(RichText));
    for (final element in titles.evaluate()) {
      final paragraph = element.renderObject! as RenderParagraph;
      final text = paragraph.text.toPlainText();
      var start = 0;
      for (final w in text.split(' ')) {
        final boxes = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: start + w.length));
        expect({for (final b in boxes) b.top.round()}, hasLength(1),
            reason: '"$w" of "$text"');
        start += w.length + 1;
        checked++;
      }
    }
    expect(checked, greaterThan(20));
    expect(tester.takeException(), isNull);
  });
}
