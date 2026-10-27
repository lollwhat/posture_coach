import 'package:coach_core/coach_core.dart';

/// [joint] with its left/right label exchanged, as in an ML Kit swap.
Joint mirrorJoint(Joint joint) {
  final n = joint.name;
  if (n.startsWith('left')) {
    return Joint.values.byName('right${n.substring(4)}');
  }
  if (n.startsWith('right')) {
    return Joint.values.byName('left${n.substring(5)}');
  }
  return joint;
}
