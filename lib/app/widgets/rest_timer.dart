import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The rest countdown between sets (M9): a ring that empties as the rest
/// runs out, with the time left as m:ss in the middle.
///
/// Screen readers hear "Rest timer, 0:25 left" (the nearest Flutter has to
/// a timer role). It is not a live region, so it does not interrupt every
/// second.
class RestTimer extends StatelessWidget {
  const RestTimer({super.key, required this.remaining, required this.total});

  final Duration remaining;
  final Duration total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fraction = total.inMilliseconds <= 0
        ? 0.0
        : (remaining.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final clock = restClock(remaining);
    return Semantics(
      key: const Key('rest-timer'),
      container: true,
      label: 'Rest timer, $clock left',
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: 200,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 10,
                  color: scheme.primary,
                  backgroundColor: scheme.outlineVariant,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.xl),
                  child: Text(
                    clock,
                    key: const Key('rest-clock'),
                    style: text.displaySmall?.copyWith(
                      fontFamily: Fonts.spaceGrotesk,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Time left rounded up to whole seconds, as m:ss ("0:30", "0:01").
String restClock(Duration remaining) {
  final s = (remaining.inMilliseconds / 1000).ceil().clamp(0, 5999);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}
