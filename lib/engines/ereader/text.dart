/// The e-reader's Devanagari, turned into the app's WX (D4).
library;

import '../../domain/domain.dart';

final _devanagari = RegExp(r'[ऀ-ॿ]');

/// Zero-width space, non-joiner and joiner: they only shape how letters are
/// drawn. Between a consonant and its virama (the live Sundarakāṇḍa has
/// द, joiner, virama, ग) the transliteration would read two syllables.
final _zeroWidth = RegExp('[\u200b\u200c\u200d]');

SanskritText sanskrit(String published) => SanskritText.from(
    published.replaceAll(_zeroWidth, ''), Script.devanagari);

/// Null when [published] holds no Devanagari: English or a Latin code, which
/// must not be converted for display.
SanskritText? sanskritOrNull(String published) =>
    _devanagari.hasMatch(published) ? sanskrit(published) : null;

/// For labels where a colon separates two names ("वाक्य:कर्म"): the app's
/// transliteration reads a colon after a letter as a typed visarga.
SanskritText sanskritKeepingColons(String published) => SanskritText(
    published.split(':').map((p) => sanskrit(p).wx).join(':'));
