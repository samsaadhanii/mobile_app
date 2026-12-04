import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/app/app.dart';
import 'package:mobile_app/app/engine_identity.dart';
import 'package:mobile_app/app/settings.dart';
import 'package:mobile_app/core/constants/app_theme.dart';
import 'package:mobile_app/domain/domain.dart';
import 'package:mobile_app/features/analyse_word/analyse_word_screen.dart';
import 'package:mobile_app/features/compare/compare_analysis_screen.dart';
import 'package:mobile_app/features/compare/compare_split_screen.dart';
import 'package:mobile_app/features/home/dhatu_index.dart';
import 'package:mobile_app/features/home/recent_inputs.dart';
import 'package:mobile_app/features/intro/intro_screen.dart';
import 'package:mobile_app/features/task_frame/engine_set.dart';
import 'package:mobile_app/features/task_frame/engines_sheet.dart';
import 'package:mobile_app/features/task_frame/task_frame.dart';
import 'package:mobile_app/features/tools/tool_entries.dart';
import 'package:mobile_app/shared/data/word_lists.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_engine.dart';
import '../support/roboto.dart';

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Starts the whole app on whatever is stored now, as a launch does.
Future<AppSettings> _launch(WidgetTester tester) async {
  final settings = await AppSettings.load();
  final recent = await RecentInputs.load();
  await tester.pumpWidget(SamApp(
    key: UniqueKey(),
    settings: settings,
    recent: recent,
    dhatuIndex: DhatuIndex.fromKeys(const []),
    dhatus: DhatuList.fromEntries(const []),
    prefixes: PrefixList.fromEntries(const []),
  ));
  await tester.pumpAndSettle();
  return settings;
}

Future<int?> _stored() async =>
    (await SharedPreferences.getInstance()).getInt('settings.introSeen');

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

final _next = find.byKey(const Key('intro-next'));
final _skip = find.byKey(const Key('intro-skip'));
final _info = find.byKey(const Key('engines-info'));

Future<void> _screen(
    WidgetTester tester, Widget screen, List<EngineId> ids) async {
  _size(tester, const Size(800, 3000));
  SharedPreferences.setMockInitialValues({});
  final settings = await AppSettings.load();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      Provider<EngineSet>.value(
          value: EngineSet({for (final id in ids) id: FakeEngine(id: id)})),
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('the introduction', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('shows on a fresh install, with its three pages',
        (tester) async {
      _size(tester, const Size(400, 800));
      await _launch(tester);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Type or paste Sanskrit'), findsOneWidget);
      expect(find.byIcon(Icons.edit_note), findsOneWidget);
      expect(_skip, findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await _tap(tester, _next);
      expect(find.text('Two engines'), findsOneWidget);
      expect(find.byIcon(Icons.alt_route), findsOneWidget);
      expect(_skip, findsOneWidget);

      await _tap(tester, _next);
      expect(find.text('Compare their answers'), findsOneWidget);
      expect(find.byIcon(Icons.compare_arrows), findsOneWidget);
      expect(find.bySemanticsLabel('Page 3 of 3'), findsOneWidget);
      expect(_skip, findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(await _stored(), isNull);
    });

    testWidgets('the pages swipe', (tester) async {
      _size(tester, const Size(400, 800));
      await _launch(tester);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Two engines'), findsOneWidget);
    });

    testWidgets('not after Start', (tester) async {
      _size(tester, const Size(400, 800));
      await _launch(tester);
      await _tap(tester, _next);
      await _tap(tester, _next);
      await _tap(tester, _next);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(await _stored(), introVersion);
      await _launch(tester);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('not after Skip', (tester) async {
      _size(tester, const Size(400, 800));
      await _launch(tester);
      await _tap(tester, _skip);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(await _stored(), introVersion);
      await _launch(tester);
      expect(find.byType(IntroScreen), findsNothing);
    });

    testWidgets('again after a close halfway', (tester) async {
      _size(tester, const Size(400, 800));
      await _launch(tester);
      await _tap(tester, _next);
      await _launch(tester);
      expect(find.byType(IntroScreen), findsOneWidget);
      expect(find.text('Type or paste Sanskrit'), findsOneWidget);
    });

    testWidgets('someone updating, with settings but no mark, sees it',
        (tester) async {
      _size(tester, const Size(400, 800));
      SharedPreferences.setMockInitialValues(
          {'settings.displayScript': 'iast'});
      await _launch(tester);
      expect(find.byType(IntroScreen), findsOneWidget);
    });

    testWidgets('Back goes to the previous page, and from the first leaves '
        'the app', (tester) async {
      _size(tester, const Size(400, 800));
      await _launch(tester);
      await _tap(tester, _next);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Type or paste Sanskrit'), findsOneWidget);
      // Not handled by the app: the platform leaves it.
      expect(await tester.binding.handlePopRoute(), isFalse);
      expect(await _stored(), isNull);
    });

    testWidgets('does not overflow with large text on a small phone',
        (tester) async {
      _size(tester, const Size(320, 480));
      SharedPreferences.setMockInitialValues({'settings.textSize': 'larger'});
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _launch(tester);
      for (var i = 0; i < 2; i++) {
        expect(tester.takeException(), isNull, reason: 'page ${i + 1}');
        await _tap(tester, _next);
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('from Settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      _size(tester, const Size(800, 3000));
      SharedPreferences.setMockInitialValues(
          {'settings.introSeen': introVersion});
      await _launch(tester);
      await _tap(
          tester,
          find.descendant(
              of: find.byType(NavigationBar), matching: find.text('Settings')));
    }

    testWidgets('Show the introduction: Skip, Start and Back return to '
        'Settings and store nothing new', (tester) async {
      await openSettings(tester);

      await _tap(tester, find.text('Show the introduction'));
      expect(find.byType(IntroScreen), findsOneWidget);
      await _tap(tester, _skip);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.text('Input script'), findsOneWidget);

      await _tap(tester, find.text('Show the introduction'));
      await _tap(tester, _next);
      await _tap(tester, _next);
      await _tap(tester, _next);
      expect(find.text('Input script'), findsOneWidget);

      await _tap(tester, find.text('Show the introduction'));
      await _tap(tester, _next);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Type or paste Sanskrit'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.text('Input script'), findsOneWidget);

      expect(await _stored(), introVersion);
    });

    testWidgets('About the two engines sits under Preferred engine and opens '
        'the sheet', (tester) async {
      await openSettings(tester);
      final row = find.text('About the two engines');
      expect(tester.getTopLeft(row).dy,
          greaterThan(tester.getTopLeft(find.text('Preferred engine')).dy));
      expect(tester.getTopLeft(row).dy,
          lessThan(tester.getTopLeft(find.text('Keep recent inputs')).dy));
      expect(tester.getTopLeft(find.text('Show the introduction')).dy,
          lessThan(tester.getTopLeft(find.text('About')).dy));
      await _tap(tester, row);
      expect(find.byType(EnginesSheet), findsOneWidget);
    });
  });

  group('About the two engines', () {
    test('the tool lists come from engineSupport, tools only', () {
      for (final id in EngineId.values) {
        expect(toolsAnsweredBy(id), [
          for (final e in toolEntries)
            if (e.task != null && engineSupport[e.task]!.contains(id)) e.nameEn,
        ]);
      }
      expect(toolsAnsweredBy(EngineId.samsaadhanii), hasLength(7));
      expect(toolsAnsweredBy(EngineId.heritage),
          [Task.analyseWord.nameEn, Task.splitText.nameEn]);
    });

    testWidgets('the ⓘ action in a task screen with the switch opens it',
        (tester) async {
      await _screen(tester, const AnalyseWordScreen(), EngineId.values);
      expect(find.byKey(const Key('engine-switch')), findsOneWidget);
      final inBar = find.descendant(of: find.byType(AppBar), matching: _info);
      expect(inBar, findsOneWidget);
      expect(_info, findsOneWidget);
      expect(find.byTooltip('About the two engines'), findsOneWidget);
      await _tap(tester, inBar);
      expect(find.byType(EnginesSheet), findsOneWidget);
      for (final id in EngineId.values) {
        expect(find.text('Answers: ${toolsAnsweredBy(id).join(', ')}.'),
            findsOneWidget);
      }
      expect(find.text('Sanskrit Heritage Platform'), findsOneWidget);
      expect(find.text('Its frequency data gives the Most frequent mark.'),
          findsOneWidget);
      expect(find.text('More about each team: Settings → About.'),
          findsOneWidget);
    });

    testWidgets('no switch, no action', (tester) async {
      await _screen(
          tester, const AnalyseWordScreen(), [EngineId.samsaadhanii]);
      expect(find.byKey(const Key('engine-switch')), findsNothing);
      expect(_info, findsNothing);
    });

    for (final (name, screen) in [
      ('an analysis', const CompareAnalysisScreen(word: SanskritText('x'))),
      ('a split', const CompareSplitScreen(text: SanskritText('x'))),
    ]) {
      testWidgets('Compare $name has it in the top bar', (tester) async {
        await _screen(tester, screen, EngineId.values);
        final inBar =
            find.descendant(of: find.byType(AppBar), matching: _info);
        expect(inBar, findsOneWidget);
        await _tap(tester, inBar);
        expect(find.byType(EnginesSheet), findsOneWidget);
      });
    }

    testWidgets('the switch keeps "Samsaadhanii" on one line at 360 dp, '
        'default text size', (tester) async {
      if (!await loadRoboto()) {
        markTestSkipped('no Roboto under FLUTTER_ROOT');
        return;
      }
      _size(tester, const Size(360, 740));
      final theme = AppTheme.lightTheme;
      for (final selected in EngineId.values) {
        await tester.pumpWidget(MaterialApp(
          theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
          home: TaskFrame(
            title: 'Analyse a word',
            input: const SizedBox(),
            engines: EngineId.values,
            selected: selected,
            onEngineChanged: (_) {},
            result: const SizedBox(),
          ),
        ));
        await tester.pumpAndSettle();
        const name = 'Samsaadhanii';
        final lines = tester
            .renderObject<RenderParagraph>(find.text(name))
            .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: name.length))
            .map((b) => b.top.round())
            .toSet();
        expect(lines, hasLength(1), reason: '${selected.name} selected');
        expect(
            tester.getSize(find.byKey(const Key('engine-switch'))).width, 328);
      }
    });

    test('the engine names are readable on the sheet, light and dark', () {
      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        final s = theme.colorScheme;
        for (final c in [samsaadhaniiColor(s), heritageColor(s)]) {
          expect(contrastRatio(c, s.surface), greaterThanOrEqualTo(4.5));
        }
      }
    });

    testWidgets('scrolls without overflow with large text on a small phone',
        (tester) async {
      _size(tester, const Size(320, 480));
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const Scaffold(body: EnginesSheet()),
        ),
      ));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(
          find.text('More about each team: Settings → About.'));
      await tester.pumpAndSettle();
      expect(find.text('More about each team: Settings → About.').hitTestable(),
          findsOneWidget);
    });
  });
}
