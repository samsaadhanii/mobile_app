import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/domain.dart';

/// `SCREENS.md` section 6: the settings, saved on the phone.

enum InputScriptSetting {
  automatic('Automatic', null),
  devanagari('Devanagari', Script.devanagari),
  iast('IAST', Script.iast),
  wx('WX', Script.wx),
  slp1('SLP1', Script.slp1),
  kyotoHarvard('Kyoto-Harvard', Script.kyotoHarvard),
  velthuis('Velthuis', Script.velthuis),
  itrans('ITRANS', Script.itrans);

  const InputScriptSetting(this.label, this.script);

  final String label;

  /// `null` for [automatic].
  final Script? script;
}

enum DisplayScriptSetting {
  devanagari('Devanagari', Script.devanagari),
  iast('IAST', Script.iast);

  const DisplayScriptSetting(this.label, this.script);

  final String label;
  final Script script;
}

enum LabelLanguage {
  sanskrit('Sanskrit'),
  english('English');

  const LabelLanguage(this.label);

  final String label;
}

/// How much larger than the phone's own text size the app's text is.
enum TextSizeSetting {
  normal('Default', 1.0),
  large('Large', 1.15),
  larger('Larger', 1.3);

  const TextSizeSetting(this.label, this.factor);

  final String label;
  final double factor;
}

/// How much of a sandhi the Join words screen shows (`SCREENS.md` 5.4):
/// the words and the letters that meet; then the name of the sandhi; then each
/// sūtra. Kept with the settings so it is remembered, but not a Settings page
/// row: it is chosen on that screen (the level is Sandhi-only for now).
enum LearnerLevel {
  basic('Basic'),
  intermediate('Intermediate'),
  advanced('Advanced');

  const LearnerLevel(this.label);

  final String label;
}

/// Where the user last was in one book (`SCREENS.md` 8.1).
class ReadingPosition {
  const ReadingPosition({
    required this.chapter,
    required this.verse,
    required this.bookTitle,
    this.section = '',
  });

  final ReaderChapterRef chapter;

  /// The verse's number, as [ReaderVerse.number].
  final String verse;

  /// As published, so the row can be written before the books have loaded.
  final String bookTitle;

  /// The published title of the part or sub-part, in a book that has them.
  final String section;

  Map<String, Object> _toJson() => {
        'part': chapter.part,
        'subPart': chapter.subPart,
        'chapter': chapter.chapter,
        'verse': verse,
        'bookTitle': bookTitle,
        'section': section,
      };

  /// Null when [stored] is not a position.
  static ReadingPosition? _fromJson(String bookId, String? stored) {
    if (stored == null) return null;
    try {
      final j = jsonDecode(stored) as Map<String, dynamic>;
      return ReadingPosition(
        chapter: ReaderChapterRef(
          bookId: bookId,
          part: j['part'] as int,
          subPart: j['subPart'] as int,
          chapter: j['chapter'] as String,
        ),
        verse: j['verse'] as String,
        bookTitle: j['bookTitle'] as String,
        section: j['section'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

/// The version of the first-launch introduction (`SCREENS.md` 1.1). Raising it
/// shows the pages again to everyone who has seen an earlier one.
const introVersion = 1;

/// The settings model, exposed with `provider`. Every change is written to
/// the phone before listeners hear about it, and read back at the next start.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs) {
    inputScript = _read(InputScriptSetting.values, _kInputScript,
        InputScriptSetting.automatic);
    displayScript = _read(
        DisplayScriptSetting.values,
        _kDisplayScript,
        DisplayScriptSetting.devanagari);
    labelLanguage =
        _read(LabelLanguage.values, _kLabels, LabelLanguage.sanskrit);
    preferredEngine =
        _read(EngineId.values, _kEngine, EngineId.samsaadhanii);
    keepRecentInputs = _prefs.getBool(_kKeepRecent) ?? true;
    learnerLevel =
        _read(LearnerLevel.values, _kLearnerLevel, LearnerLevel.basic);
    textSize =
        _read(TextSizeSetting.values, _kTextSize, TextSizeSetting.normal);
    introSeen = _prefs.getInt(_kIntroSeen) ?? 0;
  }

  static const _kInputScript = 'settings.inputScript';
  static const _kDisplayScript = 'settings.displayScript';
  static const _kLabels = 'settings.labelLanguage';
  static const _kEngine = 'settings.preferredEngine';
  static const _kKeepRecent = 'settings.keepRecentInputs';
  static const _kTextSize = 'settings.textSize';
  static const _kLearnerLevel = 'settings.learnerLevel';
  static const _kIntroSeen = 'settings.introSeen';

  /// One position per book, under the book's id.
  static const _kPosition = 'reader.position.';
  static const _kLastBook = 'reader.lastBook';

  final SharedPreferences _prefs;

  late InputScriptSetting inputScript;
  late DisplayScriptSetting displayScript;
  late LabelLanguage labelLanguage;
  late EngineId preferredEngine;
  late bool keepRecentInputs;
  late LearnerLevel learnerLevel;
  late TextSizeSetting textSize;

  /// The version of the introduction the user last left; 0 if none.
  late int introSeen;

  static Future<AppSettings> load([SharedPreferences? prefs]) async =>
      AppSettings._(prefs ?? await SharedPreferences.getInstance());

  /// A stored name that no longer exists falls back to the default.
  T _read<T extends Enum>(List<T> values, String key, T fallback) {
    final name = _prefs.getString(key);
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }

  Future<void> setInputScript(InputScriptSetting v) =>
      _setName(_kInputScript, v, () => inputScript = v);

  Future<void> setDisplayScript(DisplayScriptSetting v) =>
      _setName(_kDisplayScript, v, () => displayScript = v);

  Future<void> setLabelLanguage(LabelLanguage v) =>
      _setName(_kLabels, v, () => labelLanguage = v);

  Future<void> setPreferredEngine(EngineId v) =>
      _setName(_kEngine, v, () => preferredEngine = v);

  Future<void> setTextSize(TextSizeSetting v) =>
      _setName(_kTextSize, v, () => textSize = v);

  Future<void> setLearnerLevel(LearnerLevel v) =>
      _setName(_kLearnerLevel, v, () => learnerLevel = v);

  Future<void> setKeepRecentInputs(bool v) async {
    keepRecentInputs = v;
    await _prefs.setBool(_kKeepRecent, v);
    notifyListeners();
  }

  /// Where the user was in a book; null if never read.
  ReadingPosition? positionIn(String bookId) => ReadingPosition._fromJson(
      bookId, _prefs.getString('$_kPosition$bookId'));

  /// The position in the most recently read book.
  ReadingPosition? get lastReading {
    final book = _prefs.getString(_kLastBook);
    return book == null ? null : positionIn(book);
  }

  /// To be called when a verse is opened.
  Future<void> setReadingPosition(ReadingPosition p) async {
    final book = p.chapter.bookId;
    await _prefs.setString('$_kPosition$book', jsonEncode(p._toJson()));
    await _prefs.setString(_kLastBook, book);
    notifyListeners();
  }

  Future<void> setIntroSeen(int v) async {
    introSeen = v;
    await _prefs.setInt(_kIntroSeen, v);
    notifyListeners();
  }

  Future<void> _setName(String key, Enum v, VoidCallback apply) async {
    apply();
    await _prefs.setString(key, v.name);
    notifyListeners();
  }
}
