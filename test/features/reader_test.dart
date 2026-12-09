import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/app/app.dart';
import 'package:mobile_app/app/ereader_library.dart';
import 'package:mobile_app/app/settings.dart';
import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/engines/ereader/client.dart';
import 'package:mobile_app/features/home/dhatu_index.dart';
import 'package:mobile_app/features/home/recent_inputs.dart';
import 'package:mobile_app/features/reader/chapter_screen.dart';
import 'package:mobile_app/features/reader/reader_labels.dart';
import 'package:mobile_app/features/reader/reader_library.dart';
import 'package:mobile_app/shared/data/word_lists.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_reader.dart';

/// Every request fails, as with no connection.
class _NoNetwork implements EreaderClient {
  int calls = 0;

  @override
  Future<ClientResponse> get(List<String> path) async {
    calls++;
    throw const UnreachableException('offline');
  }
}

/// Starts the app as the phone would: what is stored is kept across calls
/// unless [stored] replaces it.
Future<AppSettings> _start(
  WidgetTester tester,
  ReaderLibrary reader, {
  Map<String, Object>? stored,
  Size size = const Size(800, 2000),
  bool openRead = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (stored != null) {
    SharedPreferences.setMockInitialValues(
        {'settings.introSeen': introVersion, ...stored});
  }
  final settings = await AppSettings.load();
  await tester.pumpWidget(SamApp(
    key: UniqueKey(),
    settings: settings,
    recent: await RecentInputs.load(),
    reader: reader,
    dhatuIndex: DhatuIndex.fromKeys(const []),
    dhatus: DhatuList.fromEntries(const []),
    prefixes: PrefixList.fromEntries(const []),
  ));
  await tester.pumpAndSettle();
  if (openRead) {
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Read')));
    await tester.pump();
    await tester.pump();
  }
  return settings;
}

const _english = {'settings.labelLanguage': 'english'};

ReadingPosition _position(ReaderBook book, String verse,
        {int part = 1, String section = ''}) =>
    ReadingPosition(
      chapter: book.parts[part - 1].subParts.first.chapters.last,
      verse: verse,
      bookTitle: book.title.published,
      section: section,
    );

void main() {
  testWidgets('the books are asked for only when the Read tab is shown',
      (tester) async {
    final reader = FakeReader();
    await _start(tester, reader, stored: {}, openRead: false);
    expect(reader.bookCalls, 0);
  });

  testWidgets('online: the Gītā first, the server\'s books, then Sarath\'s card',
      (tester) async {
    await _start(tester, FakeReader(), stored: {});
    await tester.pumpAndSettle();
    expect(find.text('Works offline'), findsOneWidget);
    expect(find.text('श्रीमद्भगवद्गीता'), findsOneWidget);
    expect(find.text('Upaniṣads'), findsOneWidget);
    expect(find.text('उपनिषद्'), findsOneWidget);
    expect(find.text('1000 Sentences'), findsOneWidget);
    expect(find.text('हितोपदेशः'), findsOneWidget);
    expect(find.text('Page by Sarath Oruganti'), findsOneWidget);
    expect(find.byKey(const Key('continue-reading')), findsNothing);

    // Two cards to a row, read left to right and then down.
    final names = [
      'श्रीमद्भगवद्गीता',
      'उपनिषद्',
      '1000 Sentences',
      'हितोपदेशः',
      'भगवद्गीता',
    ];
    final at = [for (final n in names) tester.getCenter(find.text(n))];
    expect(at[0].dx, lessThan(at[1].dx));
    expect(at[2].dy, greaterThan(at[0].dy));
    expect(at[2].dx, lessThan(at[3].dx));
    expect(at[4].dy, greaterThan(at[2].dy));
  });

  testWidgets('offline: the Gītā card, the message and Retry', (tester) async {
    final reader = FakeReader(offline: true);
    await _start(tester, reader, stored: {});
    await tester.pumpAndSettle();
    expect(find.text('Works offline'), findsOneWidget);
    expect(find.text('The other books need an internet connection'),
        findsOneWidget);
    expect(find.text('Upaniṣads'), findsNothing);
    expect(find.text('Page by Sarath Oruganti'), findsOneWidget);

    reader.offline = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Upaniṣads'), findsOneWidget);
    expect(find.text('The other books need an internet connection'),
        findsNothing);
  });

  testWidgets('a book with parts shows their titles over its chapters',
      (tester) async {
    await _start(tester, FakeReader(), stored: _english);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upaniṣads'));
    await tester.pumpAndSettle();
    expect(find.text('ईशावास्योपनिषद्'), findsOneWidget);
    expect(find.text('कठोपनिषद्'), findsOneWidget);
    expect(find.text('Chapter 1'), findsNWidgets(2));
    expect(find.text('3 verses'), findsNWidgets(2));
    expect(find.text('From the Samsaadhanii e-reader'), findsOneWidget);
  });

  testWidgets('Sanskrit labels, and a book of sentences', (tester) async {
    await _start(tester, FakeReader(verseCount: 50), stored: {});
    await tester.pumpAndSettle();
    await tester.tap(find.text('1000 Sentences'));
    await tester.pumpAndSettle();
    expect(find.text('पाठः ३'), findsOneWidget);
    expect(find.text('५० वाक्यानि'), findsOneWidget);
  });

  testWidgets('a book that cannot be reached, then Retry', (tester) async {
    final reader = FakeReader();
    await _start(tester, reader, stored: _english);
    await tester.pumpAndSettle();
    reader.offline = true;
    await tester.tap(find.text('Upaniṣads'));
    await tester.pumpAndSettle();
    expect(find.text("Can't reach the e-reader."), findsOneWidget);
    reader.offline = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('3 verses'), findsNWidgets(2));
  });

  testWidgets('a chapter lists its verses; a row opens nothing yet',
      (tester) async {
    await _start(tester, FakeReader(), stored: {
      ..._english,
      'settings.displayScript': 'iast',
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upaniṣads'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chapter 1').first);
    await tester.pumpAndSettle();
    expect(find.text('dharmakṣetre 2'), findsOneWidget);
    await tester.tap(find.text('dharmakṣetre 2'));
    await tester.pumpAndSettle();
    expect(find.byType(ChapterScreen), findsOneWidget);
  });

  testWidgets('Continue appears after a verse is opened and survives a restart',
      (tester) async {
    var settings = await _start(tester, FakeReader(), stored: {});
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('continue-reading')), findsNothing);

    // What the verse screen will do when it opens a verse (U40).
    await settings.setReadingPosition(_position(gitaBook, '47'));
    await tester.pumpAndSettle();
    expect(find.text('Continue: Gītā 2.47'), findsOneWidget);

    settings = await _start(tester, FakeReader(verseCount: 72));
    await tester.pumpAndSettle();
    expect(find.text('Continue: Gītā 2.47'), findsOneWidget);
    expect(settings.positionIn(gitaBook.id)!.verse, '47');
  });

  testWidgets('Continue opens the chapter scrolled to the verse',
      (tester) async {
    final settings = await _start(tester, FakeReader(verseCount: 72),
        stored: {}, size: const Size(400, 700));
    await settings.setReadingPosition(_position(gitaBook, '47'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('continue-reading')));
    await tester.pumpAndSettle();
    final row = find.text('धर्मक्षेत्रे ४७');
    expect(row.hitTestable(), findsOneWidget);
    expect(find.text('धर्मक्षेत्रे १').hitTestable(), findsNothing);
    expect(tester.getTopLeft(row).dy, lessThan(150));
  });

  testWidgets('one position per book; the latest is offered', (tester) async {
    final settings = await _start(tester, FakeReader(), stored: {});
    await settings.setReadingPosition(_position(gitaBook, '47'));
    await settings.setReadingPosition(_position(upanishads, '3',
        part: 2, section: 'कठोपनिषद्'));
    await tester.pumpAndSettle();
    expect(find.text('Continue: Upaniṣads, कठोपनिषद् 1.3'), findsOneWidget);
    expect(settings.positionIn(gitaBook.id)!.verse, '47');
  });

  test('the Continue row of a book of sentences, and of combined verses', () {
    expect(
        continueLabel(_position(sentencesBook, '999'), Script.devanagari),
        'Continue: 1000 Sentences · 999');
    expect(continueLabel(_position(gitaBook, '004-006'), Script.devanagari),
        'Continue: Gītā 2.4-6');
  });

  test('a stored position that cannot be read is ignored', () async {
    SharedPreferences.setMockInitialValues(
        {'reader.lastBook': 'x', 'reader.position.x': 'not json'});
    expect((await AppSettings.load()).lastReading, isNull);
  });

  testWidgets('the Gītā works with every network call failing',
      (tester) async {
    // The real engine and the real asset: reading and decoding them is real
    // work outside the test's clock, so each step waits for it.
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsWidgets);
    }

    final client = _NoNetwork();
    await _start(tester, EreaderLibrary(client: client), stored: _english);
    await waitFor(find.text('The other books need an internet connection'));
    final offlineCalls = client.calls;
    await tester.tap(find.text('Works offline'));
    // Rows of the file: verses published together are one row, so chapter 1
    // has fewer than its 47 verses.
    await waitFor(find.text('39 verses'));
    await tester.tap(find.text('Chapter 1'));
    await waitFor(find.textContaining('धर्मक्षेत्रे कुरुक्षेत्रे'));
    expect(client.calls, offlineCalls);
  });

  testWidgets('nothing overflows at Larger on 360 dp', (tester) async {
    final settings = await _start(tester, FakeReader(),
        stored: {..._english, 'settings.textSize': 'larger'},
        size: const Size(360, 640));
    await settings.setReadingPosition(_position(upanishads, '3',
        part: 2, section: 'कठोपनिषद्'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Upaniṣads'));
    await tester.tap(find.text('Upaniṣads'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chapter 1').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
