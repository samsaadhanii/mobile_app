import '../../domain/domain.dart';
import '../../sanskrit/wx_marks.dart';

final _danda = RegExp('[।॥]');
final _devanagariDigits = RegExp('[०-९]');
// "12", "1.2.3", "1-2": a number that is not part of a word.
final _verseNumber = RegExp(r'(?<![A-Za-z0-9])\d+(?:[.\-:]\d+)*\.?(?![A-Za-z0-9])');

/// Removes daṇḍa, double daṇḍa and verse numbers, which the servers do not
/// understand (U4b item 2), and tidies the spaces. WX in, WX out. The app's own
/// marks (`wx_marks.dart`) never leave it: ॐ is sent as `oM`, the other is
/// dropped, which is the WX the servers have always been sent.
String cleanForServer(SanskritText text) => withoutWxMarks(text.wx)
    .replaceAll(_danda, ' ')
    .replaceAll(_devanagariDigits, ' ')
    .replaceAll(_verseNumber, ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
