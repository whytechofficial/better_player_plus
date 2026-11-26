// Beta108 item 4 (Aadil, Nov 26, "remove the blur completely from
// the player"): there is NO blur behind the player controls anymore.
// Beta104 deleted the shared blur, beta107 brought back one
// BackdropFilter per glass button, clipped to the button's own circle
// or pill — and the rectangular blurred patch still showed behind
// every control on his phone, the clip not containing the blur over
// the video texture. So the filters were deleted outright, from the
// buttons and from the modal sheet alike.
//
// Beta109 problem 8 (Aadil, Nov 26, "remove that layer"): the slab
// was STILL there in beta108 — a rectangular patch behind every
// control, clearest above the centre circles. It was not a blur
// (there was none left); it was the painted top sheen. The sheen's
// clip — BorderRadius.circular(size/2) on an 18dp-tall box — did not
// follow the button's circle: on the short box the radius clamps to
// a stadium, so the white wash rendered full-width past the circle's
// top corners. The sheen is deleted from the control buttons now;
// the glass look is the translucent fill and the theme-primary
// hairline only. The modal sheet keeps its own top gloss: its clip
// (top radius 16) matches the panel it sits on, so it never
// overhangs, and it is not a control over the video. (The ambient
// glow is the deliberate exception: a video effect in the letterbox
// gutters, gated off by default, not a control blur — see the last
// test.)
//
// These tests assert the removal everywhere the blur used to live:
// a lone glass button, a labelled pill, a row of buttons, the pumped
// player's transport cluster and pill bar, and the modal sheet —
// plus that the fill and hairline survived the deletion, that the
// sheen is gone from the buttons, and — pixel by pixel — that
// nothing at all paints outside a glass circle.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:better_player_plus/better_player_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'better_player_mock_controller.dart';
import 'mock_video_player_controller.dart';

/// The fill a glass BetterPlayerControlButton shows at rest.
Color? _buttonFill(WidgetTester tester, Key key) {
  final container = tester.widget<AnimatedContainer>(
    find.descendant(of: find.byKey(key), matching: find.byType(AnimatedContainer)),
  );
  return (container.decoration as BoxDecoration?)?.color;
}

/// The hairline around a glass button: present exactly when the button is
/// rendering as glass.
bool _buttonHasHairline(WidgetTester tester, Key key) {
  final container = tester.widget<AnimatedContainer>(
    find.descendant(of: find.byKey(key), matching: find.byType(AnimatedContainer)),
  );
  return (container.decoration as BoxDecoration?)?.border != null;
}

/// The painted top sheen on a glass button: the one CustomPaint under
/// the button whose painter is the _GlassSheenPainter. (Every button
/// also carries one shape-border CustomPaint from the Material ink, so
/// a raw CustomPaint count cannot tell the sheen apart; the painter
/// type can.) Beta109 problem 8: the sheen is GONE from the buttons —
/// its clip did not follow the circle, so it rendered as the
/// rectangular slab behind every control.
bool _buttonHasSheen(WidgetTester tester, Key key) {
  final paints = tester.widgetList<CustomPaint>(
    find.descendant(of: find.byKey(key), matching: find.byType(CustomPaint)),
  );
  return paints.any((paint) => paint.painter.runtimeType.toString() == '_GlassSheenPainter');
}

/// No blur anywhere in the pumped tree: no BackdropFilter (the
/// beta107 per-button filters and the sheet's sigma-3 filter) and no
/// ImageFiltered over the controls either.
void _expectNoBlur(WidgetTester tester) {
  expect(find.byType(BackdropFilter), findsNothing, reason: 'no BackdropFilter anywhere in the player controls');
  expect(find.byType(ImageFiltered), findsNothing, reason: 'no ImageFiltered over the controls either');
}

/// A glass button keeps the glass look without the blur — and without
/// the painted top sheen either (beta109 problem 8: the sheen's clip
/// did not follow the button's circle, so it rendered as a rectangular
/// slab behind every control). The fill and the hairline stay; the
/// sheen is gone.
void _expectGlassWithoutBlur(WidgetTester tester, Key key) {
  expect(_buttonFill(tester, key), BetterPlayerColors.glassFill, reason: '$key keeps its glass fill');
  expect(_buttonHasHairline(tester, key), isTrue, reason: '$key keeps its hairline');
  expect(_buttonHasSheen(tester, key), isFalse, reason: '$key has no painted top sheen anymore');
}

Future<BetterPlayerMockController> _pumpablePlayer() async {
  final videoController = MockVideoPlayerController();
  final mockController = BetterPlayerMockController(
    const BetterPlayerConfiguration(
      controlsConfiguration: BetterPlayerControlsConfiguration(
        enablePlaybackSpeed: true,
        showSubtitlesButton: true,
        showQualitiesButton: true,
      ),
    ),
  );
  mockController.videoPlayerController = videoController;
  await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
  videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);
  return mockController;
}

void main() {
  setUpAll(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('glass button: no blur, light fill, hairline, no sheen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: BetterPlayerControlButton(
              key: const Key('glass_button'),
              icon: Icons.play_arrow,
              label: 'Play',
              size: 56,
              glass: true,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    const buttonKey = Key('glass_button');
    _expectNoBlur(tester);
    _expectGlassWithoutBlur(tester, buttonKey);
  });

  testWidgets('glass circle: nothing paints outside the circle', (tester) async {
    // Beta109 problem 8: the slab, pixel by pixel. The old sheen strip
    // spanned the button's full width at the top, so its white wash
    // painted past the circle's top corners; a lone glass circle on a
    // transparent background must leave every pixel outside the circle
    // untouched. A 2dp tolerance ring covers the circle edge's own
    // antialiasing; the slab reached far past it.
    const size = 56.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          color: Colors.black,
          child: Center(
            // Tight box: the button's inner Center would otherwise
            // expand to the window width under loose constraints.
            child: SizedBox(
              width: size,
              height: size,
              child: RepaintBoundary(
                key: const Key('circle_boundary'),
                child: BetterPlayerControlButton(
                  key: const Key('circle_button'),
                  icon: Icons.play_arrow,
                  label: 'Play',
                  size: size,
                  glass: true,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('circle_boundary')));
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 1.0));
    expect(image, isNotNull);
    expect(image!.width, size.toInt());
    expect(image.height, size.toInt());
    final bytes = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
    final data = bytes!.buffer.asUint8List();
    final radius = size / 2;
    final center = Offset(radius, radius);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final dx = x + 0.5 - center.dx;
        final dy = y + 0.5 - center.dy;
        if (math.sqrt(dx * dx + dy * dy) > radius + 2) {
          final i = (y * image.width + x) * 4;
          expect(data[i + 3], 0, reason: 'pixel ($x, $y) outside the circle is painted (alpha ${data[i + 3]})');
        }
      }
    }
  });

  testWidgets('glass fill is light, not dark smoke', (tester) async {
    // Beta104: the dark tint is gone (Aadil, Nov 26). The fill is a
    // near-clear white — the video shows through almost untouched —
    // not the old 0x9E1B1C1E dark charcoal at ~0.62 alpha.
    expect(BetterPlayerColors.glassFill, const Color(0x29FFFFFF));
    expect((BetterPlayerColors.glassFill.a * 255.0).round(), lessThan(64));
  });

  testWidgets('labelled glass pill: no blur, still a pill', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: BetterPlayerControlButton(
              key: const Key('pill_button'),
              icon: Icons.speed,
              label: 'Speed',
              size: 44,
              glass: true,
              showLabel: true,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    const buttonKey = Key('pill_button');
    // A labelled button is wider than tall: a pill, not a circle.
    final size = tester.getSize(find.byKey(buttonKey));
    expect(size.width, greaterThan(size.height));
    _expectNoBlur(tester);
    _expectGlassWithoutBlur(tester, buttonKey);
  });

  testWidgets('three glass buttons in a row: no blur anywhere', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  BetterPlayerControlButton(
                    key: Key('row_button_$i'),
                    icon: Icons.play_arrow,
                    label: 'Button $i',
                    size: 56,
                    glass: true,
                    onPressed: () {},
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    _expectNoBlur(tester);
    for (var i = 0; i < 3; i++) {
      _expectGlassWithoutBlur(tester, Key('row_button_$i'));
    }
  });

  testWidgets('player transport cluster: three separate circles, no blur', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockController = await _pumpablePlayer();
    await tester.pumpWidget(MaterialApp(home: BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const playPauseKey = Key('better_player_material_controls_play_pause_button');
    const skipBackKey = Key('better_player_material_controls_skip_back_button');
    const skipForwardKey = Key('better_player_material_controls_skip_forward_button');
    for (final key in [playPauseKey, skipBackKey, skipForwardKey]) {
      expect(find.byKey(key), findsOneWidget);
      // Centre controls stay icon-only circles.
      expect(
        tester.widget<BetterPlayerControlButton>(find.byKey(key)).showLabel,
        isFalse,
        reason: '$key stays a circle',
      );
      _expectGlassWithoutBlur(tester, key);
    }
    _expectNoBlur(tester);
  });

  testWidgets('player pill bar: labelled pills, glass look, no blur', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockController = await _pumpablePlayer();
    await tester.pumpWidget(MaterialApp(home: BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const speedKey = Key('better_player_speed_button');
    const lockKey = Key('better_player_lock_button');
    for (final key in [speedKey, lockKey]) {
      expect(find.byKey(key), findsOneWidget);
      _expectGlassWithoutBlur(tester, key);
    }
    _expectNoBlur(tester);
  });

  testWidgets('modal sheet: solid dark panel, no blur', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockController = await _pumpablePlayer();
    await tester.pumpWidget(MaterialApp(home: BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    tester.widget<BetterPlayerControlButton>(find.byKey(const Key('better_player_speed_button'))).onPressed!();
    await tester.pumpAndSettle();

    expect(find.byType(BetterPlayerModalSheet), findsOneWidget);
    // The sheet keeps its solid dark panel fill (was a 0.62-alpha
    // fill over a sigma-3 blur), its drag handle and its header.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == const Color(0xFF17181A),
      ),
      findsOneWidget,
      reason: 'the sheet panel is solid dark, not translucent over blur',
    );
    expect(find.byType(BetterPlayerSpeedSelector), findsOneWidget);
    _expectNoBlur(tester);
  });

  test('ambient glow stays off by default, so nothing blurs the video', () {
    // The deliberate exception: the glow is a video effect in the
    // letterbox gutters, not a control blur — and it is opt-in. The
    // pumped-player tests above run with the default (off), which is
    // why they can assert no ImageFiltered at all.
    expect(const BetterPlayerConfiguration().enableAmbientGlow, isFalse);
  });

  testWidgets('gesture pill: the app glass pill, not the stock black pill',
      (tester) async {
    // Beta110 item 6: the volume/brightness feedback pill (and the
    // seek/hold-speed pill — the same widget) was the one player
    // control still on its own stock style: black at 65% with no
    // border. It is the app's glass pill now — the near-clear fill and
    // the theme-primary hairline every other player control uses
    // (beta91 item 4a: gold in the brand theme, the dynamic colour
    // when Material 3 theming is on).
    const gold = Color(0xFFD89838);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          colorScheme: const ColorScheme.dark(primary: gold),
        ),
        home: const Material(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BetterPlayerGesturePill(
                  icon: Icons.volume_up,
                  label: '64%',
                  value: 0.64,
                ),
                SizedBox(height: 12),
                BetterPlayerGesturePill(
                  icon: Icons.brightness_6,
                  label: '26%',
                  value: 0.26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(BetterPlayerGesturePill), findsNWidgets(2));
    for (final pill in tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(BetterPlayerGesturePill),
        matching: find.byType(DecoratedBox),
      ),
    )) {
      final decoration = pill.decoration as BoxDecoration;
      expect(decoration.color, BetterPlayerColors.glassFill);
      expect(decoration.border, isNotNull);
      expect(
        (decoration.border as Border).top.color,
        gold.withValues(alpha: 0.28),
      );
    }
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
