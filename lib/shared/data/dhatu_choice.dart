import '../../domain/domain.dart';
import '../../sanskrit/transliteration.dart';
import 'word_lists.dart';

/// The dhātu of the list that a root is, told by its gaṇa and homonym number:
/// कृ of करोति is not the कृ of class 1, which the bare root would open. One
/// rule for the Reader's word sheet and Analyse a word. Null when [features]
/// and [homonym] give nothing to choose by (the caller falls back to the root).
String? dhatuKeyFor(DhatuList dhatus,
    {required SanskritText? root,
    required Iterable<Feature> features,
    int? homonym}) {
  if (root == null) return null;
  final wx = root.wx;
  final gana = features
      .where((f) => f.kind == FeatureKind.gana && f.value.iast.isNotEmpty)
      .map((f) => toWx(f.value.iast, Script.iast))
      .firstOrNull;
  var keys = dhatus.keysFor(wx);
  if (gana != null) {
    keys = [
      for (final k in keys)
        if (k.split('_').elementAtOrNull(2) == gana) k,
    ];
  }
  final numbered = homonym == null
      ? null
      : keys.where((k) => k.split('_').first == '$wx$homonym').firstOrNull;
  return numbered ?? (gana == null ? null : keys.firstOrNull);
}

/// How the voice of a verb that comes from a root with sanādi suffixes is
/// opened: a causative (only ṇic) in the ṇijanta voice; the desiderative and
/// the intensive have no forms in the generator (null: no "All forms").
/// A verb with no sanādi is in the voice [VerbPrayoga.kartari].
({bool offered, VerbPrayoga prayoga}) verbVoiceFor(Iterable<Feature> features) {
  final sanadis = [
    for (final f in features)
      if (f.kind == FeatureKind.sanadi) f.value,
  ];
  if (sanadis.isEmpty) return (offered: true, prayoga: VerbPrayoga.kartari);
  if (sanadis.length == 1 && sanadis.single == FeatureValue.nic) {
    return (offered: true, prayoga: VerbPrayoga.nijanta);
  }
  return (offered: false, prayoga: VerbPrayoga.kartari);
}
