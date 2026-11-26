// Beta104: the beta100 shared blur is gone. It rendered as one huge pill
// across the three centre controls (the gaps between the circles blurred
// too, so the stadium shape read as a single bar, not three circles),
// and any blur over moving video costs frames — the home screen dropped
// frames too, on Aadil's phone and a friend's. So there is no
// BackdropFilter anywhere in the player controls now: the buttons keep
// their translucent fill, hairline and top sheen and nothing else, and
// the fill lost its dark tint (a light, near-clear white now). The glass
// look must survive the change, so these tests assert both halves: the
// fill/border are still there, and the blur layers are down to zero in
// the controls. (The modal sheet keeps a light sigma-3 blur — a transient
// picker over static video — and the ambient glow is untouched.)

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

int _backdropFiltersUnder(WidgetTester tester, Key key) => find
    .descendant(of: find.byKey(key), matching: find.byType(BackdropFilter))
    .evaluate()
    .length;

int _backdropFiltersAbove(WidgetTester tester, Key key) => find
    .ancestor(of: find.byKey(key), matching: find.byType(BackdropFilter))
    .evaluate()
    .length;

void main() {
  setUpAll(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('glass button: no BackdropFilter, light fill, hairline', (tester) async {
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
    expect(_backdropFiltersUnder(tester, buttonKey), 0, reason: 'a glass button carries no blur of its own');
    expect(_backdropFiltersAbove(tester, buttonKey), 0, reason: 'nothing above it blurs either');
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

  testWidgets('three glass buttons in a row: no BackdropFilter anywhere between them', (tester) async {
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

    expect(find.byType(BackdropFilter), findsNothing,
        reason: 'no shared blur behind the row — that is what rendered as one huge pill');
    for (var i = 0; i < 3; i++) {
      final key = Key('row_button_$i');
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill);
      expect(_buttonHasHairline(tester, key), isTrue);
    }
  });

  testWidgets('player transport cluster: three separate circles, no shared blur above', (tester) async {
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
      expect(_backdropFiltersUnder(tester, key), 0, reason: '$key must not carry its own blur');
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill, reason: '$key must stay glass');
    }
    expect(
      _backdropFiltersAbove(tester, playPauseKey),
      0,
      reason: 'no shared blur above the centre cluster — the beta100 one rendered as one huge pill',
    );
  });

  testWidgets('player pill bar: pills blur-free, no shared blur above', (tester) async {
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
      expect(_backdropFiltersUnder(tester, key), 0, reason: '$key must not carry its own blur');
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill, reason: '$key must stay glass');
    }
    expect(
      _backdropFiltersAbove(tester, speedKey),
      0,
      reason: 'no shared blur above the pill bar — the beta100 one blurred the whole bar as one strip',
    );
  });
}
