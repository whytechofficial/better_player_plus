// Beta107 item 4(e) (Aadil, Nov 26, "make that square into a circle
// on that circled areas, and turn that square into a pill on the pill
// areas"): the blur is BACK in the player controls, but SHAPE-MATCHED.
// Beta104 deleted every filter (the beta100 shared blur read as one
// huge pill across the centre cluster and a wide strip behind the pill
// bar); the rectangles he still saw in his screenshots are that shared
// blur's shape. Each glass button now carries ONE BackdropFilter of its
// own, clipped to the button's own shape — a circle behind a round
// control, a pill behind a labelled pill control — never a rectangle,
// never a shared strip behind a row. (The modal sheet keeps its light
// sigma-3 blur — a transient picker over static video — and the ambient
// glow is untouched.)
//
// These tests assert both halves: every glass button has exactly one
// filter, clipped to its own stadium radius, and no filter sits above
// a button or a row (no shared blur anywhere).

import 'package:better_player_plus/better_player_plus.dart';
import 'package:flutter/material.dart';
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

/// The BackdropFilters under a button: exactly one, shape-matched.
List<BackdropFilter> _filtersUnder(WidgetTester tester, Key key) =>
    tester.widgetList<BackdropFilter>(
      find.descendant(of: find.byKey(key), matching: find.byType(BackdropFilter)),
    ).toList();

int _filtersAbove(WidgetTester tester, Key key) => find
    .ancestor(of: find.byKey(key), matching: find.byType(BackdropFilter))
    .evaluate()
    .length;

/// A filter is shape-matched when it sits inside a ClipRRect whose
/// radius is half the button's own height — a circle for an icon-only
/// button (height == width), a stadium pill for a labelled one (wider
/// than tall). A filter with no ClipRRect ancestor, or a radius that
/// does not match the button, would blur a rectangle behind the control.
void _expectShapeMatchedBlur(WidgetTester tester, Key key) {
  final filters = _filtersUnder(tester, key);
  expect(filters, hasLength(1), reason: '$key carries exactly one blur');
  // The blur clip is the FIRST ClipRRect above the filter (the
  // filter's own parent); anything further up is the player's own
  // clipping, not this blur's shape.
  final clips = tester.widgetList<ClipRRect>(
    find.ancestor(
      of: find.byWidget(filters.single),
      matching: find.byType(ClipRRect),
    ),
  );
  expect(clips, isNotEmpty,
      reason: '$key blur is clipped to the control shape, never a rectangle');
  final clipRRect = clips.first;
  final height = tester.getSize(find.byKey(key)).height;
  expect(
    clipRRect.borderRadius,
    BorderRadius.circular(height / 2),
    reason: '$key blur radius is half the control height (circle or pill)',
  );
}

void main() {
  setUpAll(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('glass button: one shape-matched blur, light fill, hairline',
      (tester) async {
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
    _expectShapeMatchedBlur(tester, buttonKey);
    expect(_filtersAbove(tester, buttonKey), 0,
        reason: 'nothing above it blurs either — no shared strip');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
    expect(_buttonHasHairline(tester, buttonKey), isTrue);
  });

  testWidgets('glass fill is light, not dark smoke', (tester) async {
    // Beta104: the dark tint is gone (Aadil, Nov 26). The fill is a
    // near-clear white — the video shows through almost untouched —
    // not the old 0x9E1B1C1E dark charcoal at ~0.62 alpha.
    expect(BetterPlayerColors.glassFill, const Color(0x29FFFFFF));
    expect((BetterPlayerColors.glassFill.a * 255.0).round(), lessThan(64));
  });

  testWidgets('labelled glass button: the blur is a pill, not a rectangle',
      (tester) async {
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
    // A labelled button is wider than tall: the clip is a stadium.
    final size = tester.getSize(find.byKey(buttonKey));
    expect(size.width, greaterThan(size.height));
    _expectShapeMatchedBlur(tester, buttonKey);
    expect(_filtersAbove(tester, buttonKey), 0);
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
  });

  testWidgets('three glass buttons in a row: one clipped blur each, none shared',
      (tester) async {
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

    // Three buttons, three filters — one per button, none shared
    // behind the row (that is what rendered as one huge pill).
    expect(find.byType(BackdropFilter), findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      final key = Key('row_button_$i');
      _expectShapeMatchedBlur(tester, key);
      expect(_filtersAbove(tester, key), 0);
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill);
      expect(_buttonHasHairline(tester, key), isTrue);
    }
  });

  testWidgets('player transport cluster: three separate circles, each blurred',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.pumpWidget(MaterialApp(home: BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const playPauseKey = Key('better_player_material_controls_play_pause_button');
    const skipBackKey = Key('better_player_material_controls_skip_back_button');
    const skipForwardKey = Key('better_player_material_controls_skip_forward_button');
    for (final key in [playPauseKey, skipBackKey, skipForwardKey]) {
      expect(find.byKey(key), findsOneWidget);
      _expectShapeMatchedBlur(tester, key);
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill, reason: '$key must stay glass');
    }
    expect(
      _filtersAbove(tester, playPauseKey),
      0,
      reason: 'no shared blur above the centre cluster — the beta100 one rendered as one huge pill',
    );
  });

  testWidgets('player pill bar: each pill blurred to its own shape',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.pumpWidget(MaterialApp(home: BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const speedKey = Key('better_player_speed_button');
    const lockKey = Key('better_player_lock_button');
    for (final key in [speedKey, lockKey]) {
      expect(find.byKey(key), findsOneWidget);
      _expectShapeMatchedBlur(tester, key);
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill, reason: '$key must stay glass');
    }
    expect(
      _filtersAbove(tester, speedKey),
      0,
      reason: 'no shared blur above the pill bar — the beta100 one blurred the whole bar as one strip',
    );
  });
}
