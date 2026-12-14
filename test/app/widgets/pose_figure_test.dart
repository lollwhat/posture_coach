/// The pose figure (U1, D54): drawn from one demonstration frame, fitted to
/// its box, far limbs grey, and an empty box when joints are missing.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderCustomPaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/dev_tools.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';
import 'package:posture_coach/app/widgets/pose_figure.dart';
import 'package:posture_coach/app/widgets/widget_gallery.dart';

import '../../support/accessibility.dart';

/// A standing figure, 100 wide and about 300 tall, facing the camera.
Map<Joint, ImagePoint> _standing() => {
  Joint.nose: const ImagePoint(150, 40),
  Joint.leftShoulder: const ImagePoint(190, 90),
  Joint.rightShoulder: const ImagePoint(110, 90),
  Joint.leftElbow: const ImagePoint(200, 150),
  Joint.rightElbow: const ImagePoint(100, 150),
  Joint.leftWrist: const ImagePoint(200, 200),
  Joint.rightWrist: const ImagePoint(100, 200),
  Joint.leftHip: const ImagePoint(175, 200),
  Joint.rightHip: const ImagePoint(125, 200),
  Joint.leftKnee: const ImagePoint(175, 270),
  Joint.rightKnee: const ImagePoint(125, 270),
  Joint.leftAnkle: const ImagePoint(175, 340),
  Joint.rightAnkle: const ImagePoint(125, 340),
};

DemonstrationClip _clip(Map<Joint, ImagePoint> points) => DemonstrationClip(
  exercise: 'test',
  cameraView: CameraView.front,
  imageWidth: 400,
  imageHeight: 400,
  sourceFixture: 'take.json',
  sourceRep: 1,
  minLikelihood: 0.5,
  frames: [DemonstrationFrame(time: Duration.zero, points: points)],
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  useScreen(tester, const Size(390, 844));
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

bool _shirt(Symbol method, List<dynamic> args) =>
    method == #drawPath &&
    (args.last as Paint).color.toARGB32() == D54.accent.toARGB32();

void main() {
  testWidgets('draws a test clip\'s frame in its box', (tester) async {
    await _pump(
      tester,
      PoseFigure(clip: _clip(_standing()), frameIndex: 0, size: 56),
    );
    final paint = find.byKey(const ValueKey('pose-figure'));
    expect(paint, findsOneWidget);
    expect(tester.getSize(paint), const Size.square(56));
    expect(
      paint,
      paints
        ..path(color: D54.figure) // feet and legs
        ..path(color: D54.figure)
        ..something(_shirt) // sleeves and shirt
        ..something(_shirt)
        ..something(_shirt)
        ..path(color: D54.figure), // rounded head
    );
  });

  testWidgets('a clip with a missing joint gives an empty box', (tester) async {
    for (final missing in [Joint.nose, Joint.leftAnkle, Joint.rightWrist]) {
      final points = _standing()..remove(missing);
      await _pump(
        tester,
        PoseFigure(clip: _clip(points), frameIndex: 0, size: 56),
      );
      expect(find.byKey(const ValueKey('pose-figure')), findsNothing);
      expect(
        tester.getSize(find.byKey(const ValueKey('pose-figure-empty'))),
        const Size.square(56),
        reason: 'missing ${missing.name}',
      );
    }
  });

  testWidgets('a frame index outside the clip gives an empty box', (
    tester,
  ) async {
    await _pump(
      tester,
      PoseFigure(clip: _clip(_standing()), frameIndex: 3, size: 56),
    );
    expect(find.byKey(const ValueKey('pose-figure-empty')), findsOneWidget);
  });

  testWidgets(
    'the far side is grey and drawn first; a front view has no grey leg',
    (tester) async {
      await _pump(
        tester,
        PoseFigure(
          clip: _clip(_standing()),
          frameIndex: 0,
          size: 56,
          farSide: Side.right,
        ),
      );
      final paint = find.byKey(const ValueKey('pose-figure'));
      expect(
        paint,
        paints
          ..path(color: D54.figureFar)
          ..path(color: D54.figureFar)
          ..line(color: D54.figure),
      );
      await _pump(
        tester,
        PoseFigure(clip: _clip(_standing()), frameIndex: 0, size: 56),
      );
      expect(
        find.byKey(const ValueKey('pose-figure')),
        isNot(paints..path(color: D54.figureFar)),
      );
    },
  );

  group('fitting', () {
    PoseFigurePainter painter({bool mirror = false}) => PoseFigurePainter(
      points: _standing(),
      farSide: null,
      mirror: mirror,
      ink: D54.figure,
      far: D54.figureFar,
    );

    test('every joint lands inside the box, with one scale for both axes', () {
      for (final size in [const Size(56, 56), const Size(136, 80)]) {
        final (:scale, :offset) = painter().fit(size);
        for (final p in _standing().values) {
          final at = Offset(p.x, p.y) * scale + offset;
          expect(
            (Offset.zero & size).contains(at),
            isTrue,
            reason: '$p in $size',
          );
        }
        // Taller than wide: the height fills the box less its margins.
        final stroke = size.shortestSide * PoseFigurePainter.strokeShare;
        final pad =
            size.shortestSide * PoseFigurePainter.marginShare + stroke / 2;
        final top = 40 - 0.3 * 110; // head top: nose minus the head radius
        expect((340 - top) * scale, closeTo(size.height - 2 * pad, 1e-6));
      }
    });

    test('mirroring flips left and right', () {
      final size = const Size(100, 100);
      final plain = painter().fit(size);
      final flipped = painter(mirror: true).fit(size);
      final left = _standing()[Joint.leftWrist]!;
      final x = left.x * plain.scale + plain.offset.dx;
      final xm = -left.x * flipped.scale + flipped.offset.dx;
      // The anatomical left wrist is on the image's right (x 200 of
      // 100–200), and on the left when mirrored.
      expect(x, greaterThan(50));
      expect(xm, lessThan(50));
      expect(xm, closeTo(100 - x, 1e-6));
    });
  });

  testWidgets('is a labelled image only when given a label', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      PoseFigure(
        clip: _clip(_standing()),
        frameIndex: 0,
        size: 56,
        semanticLabel: 'Silhouette of a wall slide',
      ),
    );
    expect(find.bySemanticsLabel('Silhouette of a wall slide'), findsOneWidget);
    await _pump(
      tester,
      PoseFigure(clip: _clip(_standing()), frameIndex: 0, size: 56),
    );
    expect(
      tester.getSemantics(find.byType(PoseFigure)).getSemanticsData().label,
      isEmpty,
    );
    handle.dispose();
  });

  for (final id in ['wall_slide', 'split_squat']) {
    test(
      '$id: rendered feet stay planted and artwork fits throughout playback',
      () async {
        final clip = DemonstrationClip.decode(
          File('assets/demos/$id.json').readAsStringSync(),
        );
        final motion = FigureMotion(clip);
        final bounds = PoseFigurePainter.unionBounds(
          clip.frames.map((f) => f.points),
          mirror: true,
        );
        final side = id == 'split_squat';
        const n = 132;
        List<int>? soles;
        for (var i = 0; i < clip.frames.length; i++) {
          final painter = PoseFigurePainter(
            points: clip.frames[i].points,
            index: i,
            motion: motion,
            farSide: side ? Side.right : null,
            mirror: true,
            ink: D54.figure,
            far: D54.figureFar,
            rawBounds: bounds,
          );
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder), const Size.square(132));
          final picture = recorder.endRecording();
          final image = await picture.toImage(n, n);
          final bytes = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
          picture.dispose();
          final pixels = <int>[];
          for (var j = 0; j < n * n; j++) {
            if (bytes[j * 4 + 3] > 127) pixels.add(j);
          }
          expect(pixels, isNotEmpty);
          expect(
            pixels.any(
              (j) => j % n == 0 || j % n == n - 1 || j < n || j >= n * (n - 1),
            ),
            isFalse,
            reason: 'frame $i clipped',
          );
          // Compare the lowest two rows of each shoe independently.
          final contacts = <int>[];
          for (final left in [true, false]) {
            final half = pixels.where((j) => (j % n < n / 2) == left);
            final bottom = half.last ~/ n;
            contacts.addAll(half.where((j) => j ~/ n >= bottom - 1));
          }
          soles ??= contacts;
          expect(contacts, soles, reason: 'foot moved at frame $i');
        }
      },
    );

    testWidgets('$id: the shipped clip draws a figure', (tester) async {
      final exercise = ExerciseDefinition.fromJson(
        jsonDecode(File('assets/exercises/$id.json').readAsStringSync())
            as Map<String, Object?>,
      );
      final clip = DemonstrationClip.decode(
        File('assets/demos/$id.json').readAsStringSync(),
      );
      await _pump(
        tester,
        PoseFigure(
          clip: clip,
          frameIndex: figureFrameIndex(clip, exercise),
          farSide: figureFarSide(exercise),
          size: 92,
        ),
      );
      expect(find.byKey(const ValueKey('pose-figure')), findsOneWidget);
      expect(
        tester.renderObject<RenderCustomPaint>(
          find.byKey(const ValueKey('pose-figure')),
        ),
        paints
          ..something(_shirt)
          ..something(
            (method, args) =>
                method == #drawPath &&
                (args.last as Paint).color.toARGB32() == D54.figure.toARGB32(),
          ),
      );
    });
  }

  group('widget gallery (dev tools)', () {
    // Read synchronously: real file I/O does not complete in the fake
    // async zone of a widget test.
    Future<String> read(String path) async => File(path).readAsStringSync();

    testWidgets('shows every shared widget and a figure per exercise', (
      tester,
    ) async {
      useScreen(tester, tallScreen);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: WidgetGalleryScreen(loadAsset: read),
        ),
      );
      await tester.pumpAndSettle();
      // Two rows with a figure tile, and two large figures.
      expect(find.byKey(const ValueKey('pose-figure')), findsNWidgets(4));
      expect(find.text('Widget gallery (dev)'), findsOneWidget);
      await expectMeetsGuidelines(tester);
    });

    testWidgets('is reached from the developer screen', (tester) async {
      useScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        MaterialApp(theme: buildAppTheme(), home: const DevHomeScreen()),
      );
      expect(find.byKey(const ValueKey('dev_widget_gallery')), findsOneWidget);
    });
  });
}
