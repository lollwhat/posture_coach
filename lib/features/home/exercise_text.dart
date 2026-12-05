import 'package:coach_core/coach_core.dart';

/// "1 set of 10 reps", "2 sets of 10 reps on each side" or "1 set: hold for
/// 20 seconds". [sets] is the exercise's current set level (D30), not the
/// catalogue's starting sets.
String dosageText(Dosage dosage, {required int sets}) {
  final setsText = '$sets ${sets == 1 ? 'set' : 'sets'}';
  final side = dosage.perSide ? ' on each side' : '';
  return switch (dosage) {
    Dosage(:final reps?) =>
      '$setsText of $reps ${reps == 1 ? 'rep' : 'reps'}'
          '$side',
    Dosage(:final holdSeconds) =>
      '$setsText: hold for $holdSeconds seconds$side',
  };
}

/// The camera view the exercise needs (PP-1): "Front view" or "Side view".
String cameraViewText(CameraView view) => switch (view) {
  CameraView.front => 'Front view',
  CameraView.side => 'Side view',
};

/// "1 exercise" or "2 exercises".
String exerciseCountText(int n) => '$n ${n == 1 ? 'exercise' : 'exercises'}';

/// The set offer (D30, developer's wording 3 Dec): "Last time felt about
/// right. Do 2 sets this time?". Only Too easy and About right lead to an
/// offer ([setsToOffer]).
String setOfferText(FeelRating rating, int sets) {
  final felt = switch (rating) {
    FeelRating.tooEasy => 'too easy',
    FeelRating.aboutRight => 'about right',
    FeelRating.tooHard => 'too hard',
  };
  return 'Last time felt $felt. Do $sets sets this time?';
}
