/// Two marks the app adds to its WX for what WX cannot say (U41).
///
/// Standard WX has no letter for ॐ, and in WX `rq` can only mean र with the
/// vowel sign ृ, so ॐ and र्ऋ would come back from WX as ओं and रृ. They are
/// private-use characters: outside the WX alphabet, never typed, and used
/// nowhere else in `lib/`. Only a conversion from Devanagari writes them;
/// nothing outside the app ever sees them (`cleanForServer`).
library;

/// ॐ.
const wxOm = '\uE000';

/// A vowel letter that follows a consonant with no vowel of its own, as in
/// र्ऋ: the consonant is closed, and the vowel after it is a letter.
const wxVowelAfterVirama = '\uE001';

/// [wx] as the servers and the other scripts know it: ॐ as `oM`, the other
/// mark dropped (the same WX as before the marks).
String withoutWxMarks(String wx) =>
    wx.replaceAll(wxOm, 'oM').replaceAll(wxVowelAfterVirama, '');
