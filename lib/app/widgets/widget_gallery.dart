import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_sheet.dart';
import 'buttons.dart';
import 'choice_group.dart' show Choice;
import 'floating_tab_bar.dart';
import 'list_row.dart';
import 'pose_figure.dart';
import 'rep_row.dart';
import 'segmented_toggle.dart';
import 'value_stepper.dart';

/// Developer screen (dev tools only): every U1 shared widget, the type and
/// the colours, so fonts and colours can be checked on the iPhone (U1 done
/// when). The data shown is sample data, not the user's.
class WidgetGalleryScreen extends StatefulWidget {
  const WidgetGalleryScreen({super.key, this.loadAsset});

  /// Reads a text asset; tests pass the project files.
  final Future<String> Function(String path)? loadAsset;

  @override
  State<WidgetGalleryScreen> createState() => _WidgetGalleryScreenState();
}

/// A demonstration clip with its exercise, ready to draw.
typedef _Figure = ({
  String name,
  DemonstrationClip clip,
  int frame,
  Side? farSide,
});

class _WidgetGalleryScreenState extends State<WidgetGalleryScreen> {
  static const _ids = ['wall_slide', 'split_squat'];

  late final Future<List<_Figure>> _figures = _load();
  String _toggle = 'routines';
  int _sets = 2;
  int _rest = 45;
  int _tab = 0;

  Future<List<_Figure>> _load() async {
    final read = widget.loadAsset ?? rootBundle.loadString;
    return [
      for (final id in _ids)
        await () async {
          final exercise = ExerciseDefinition.fromJson(
            jsonDecode(await read('assets/exercises/$id.json'))
                as Map<String, Object?>,
          );
          final clip = DemonstrationClip.decode(
            await read('assets/demos/$id.json'),
          ).croppedToFigure(marginShare: 0);
          return (
            name: exercise.name,
            clip: clip,
            frame: figureFrameIndex(clip, exercise),
            farSide: figureFarSide(exercise),
          );
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final serif = SerifText.of(context);
    final colors = CoachColors.of(context);
    Widget heading(String s) => Padding(
      padding: const EdgeInsets.only(top: Spacing.xl, bottom: Spacing.m),
      child: Text(s, style: text.bodySmall),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Widget gallery (dev)')),
      body: FutureBuilder(
        future: _figures,
        builder: (context, snap) {
          final figures = snap.data ?? const <_Figure>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screen,
              0,
              Spacing.screen,
              Spacing.xl,
            ),
            children: [
              heading('Type'),
              Text('Thursday', style: text.headlineMedium),
              Text('Physio plan, morning', style: serif.nameMedium),
              Text('Wall slide', style: serif.item),
              Text('2 × 12 · 45 s rest · 0123456789', style: text.bodySmall),
              Text('Stop if this causes pain', style: serif.note),
              // Live numbers (D56): tabular figures, so the count and
              // countdown do not shift as they change.
              Text('12  0:30', style: text.displayMedium),
              Text('1111 / 8888', style: text.titleLarge),
              heading('Colour'),
              Wrap(
                spacing: Spacing.s,
                runSpacing: Spacing.s,
                children: [
                  for (final (name, c) in [
                    ('page', theme.colorScheme.surface),
                    ('detail', colors.detailPage),
                    ('row', colors.row),
                    ('ink', theme.colorScheme.onSurface),
                    ('secondary', theme.colorScheme.onSurfaceVariant),
                    ('muted', colors.muted),
                    ('line', colors.line),
                    ('accent', colors.accent),
                    ('tint', colors.accentTint),
                    ('cue', colors.cueMarkerLine),
                  ])
                    Column(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: colors.divider),
                          ),
                        ),
                        Text(name, style: text.labelSmall),
                      ],
                    ),
                ],
              ),
              heading('Buttons'),
              PrimaryButton(
                label: 'Start',
                icon: Icons.play_arrow_rounded,
                onPressed: () {},
              ),
              const SizedBox(height: Spacing.s),
              SecondaryButton(label: 'Skip squat', onPressed: () {}),
              const SizedBox(height: Spacing.s),
              SecondaryButton(
                label: 'End routine',
                outlined: true,
                compact: true,
                expand: false,
                onPressed: () {},
              ),
              const SizedBox(height: Spacing.s),
              const PrimaryButton(label: 'Disabled', onPressed: null),
              heading('Rows'),
              for (final f in figures) ...[
                FigureListRow(
                  title: f.name,
                  subtitle: '2 × 12 · Front view',
                  detail: 'Last time: Tue, 12 reps',
                  figure: PoseFigure(
                    clip: f.clip,
                    frameIndex: f.frame,
                    farSide: f.farSide,
                    size: 44,
                  ),
                  onTap: () {},
                ),
                const SizedBox(height: Spacing.s),
              ],
              heading('Figures'),
              Row(
                children: [
                  for (final f in figures) ...[
                    Container(
                      width: 136,
                      height: 136,
                      decoration: BoxDecoration(
                        color: colors.accentTint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: PoseFigure(
                        clip: f.clip,
                        frameIndex: f.frame,
                        farSide: f.farSide,
                        size: 92,
                        semanticLabel: 'Stick figure of ${f.name}',
                      ),
                    ),
                    const SizedBox(width: Spacing.m),
                  ],
                ],
              ),
              heading('Toggle'),
              SegmentedToggle(
                semanticsLabel: 'Show',
                segments: const [
                  Choice('routines', 'Routines'),
                  Choice('exercises', 'Exercises'),
                ],
                selected: _toggle,
                onSelected: (v) => setState(() => _toggle = v),
              ),
              heading('Stepper and sheet'),
              ValueStepper(
                label: 'Sets',
                value: _sets,
                min: 1,
                max: 5,
                decreaseLabel: 'Fewer sets',
                increaseLabel: 'More sets',
                onChanged: (v) => setState(() => _sets = v),
              ),
              SecondaryButton(
                label: 'Open a sheet',
                onPressed: () => showAppSheet<void>(
                  context: context,
                  builder: (context) => StatefulBuilder(
                    builder: (context, setSheet) => AppSheet(
                      title: 'Squat dose',
                      subtitle: 'Set it to what your plan says',
                      actionLabel: 'Reset',
                      onAction: () => setSheet(() => _rest = 45),
                      primaryLabel: 'Done',
                      onPrimary: () => Navigator.of(context).pop(),
                      child: DividedRows(
                        children: [
                          ValueStepper(
                            label: 'Rest between sets',
                            value: _rest,
                            min: 0,
                            max: 180,
                            step: 15,
                            format: (s) => '$s s',
                            decreaseLabel: 'Less rest',
                            increaseLabel: 'More rest',
                            onChanged: (v) => setSheet(() => _rest = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              heading('Rep row and bar'),
              Wrap(
                spacing: Spacing.xs + 2,
                runSpacing: Spacing.xs + 2,
                children: [
                  for (var i = 1; i <= 8; i++)
                    RepMarkerPill(
                      marker: RepMarker(number: i, cued: i == 6 || i == 7),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.m),
              const SizedBox(
                width: 88,
                child: RepBar(withoutCue: 22, withCue: 2),
              ),
              // White with a hairline edge (D55): check it stands apart from
              // the page on the iPhone.
              heading('Tab bar'),
              FloatingTabBar(
                tabs: const [
                  FloatingTab(icon: Icons.home_outlined, label: 'Home'),
                  FloatingTab(icon: Icons.list, label: 'Exercises'),
                  FloatingTab(icon: Icons.history, label: 'History'),
                ],
                currentIndex: _tab,
                onSelected: (i) => setState(() => _tab = i),
              ),
            ],
          );
        },
      ),
    );
  }
}
