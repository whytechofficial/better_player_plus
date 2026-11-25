// Beta100 item 5: player controls dropped frames while visible, because
// every glass control carried its own BackdropFilter (sigma 20) over the
// moving video — the centre cluster and the pill bar re-blurred their
// regions on every video frame. The fix: one shared BackdropFilter per
// control region (sigma 10, Aadil's pick), with the individual buttons
// rendering their translucent fill, hairline and sheen but no filter of
// their own (`blur: false`). The glass look must survive the change, so
// these tests assert both halves: the fill/border are still there, and
// the blur layers are down to one per region.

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

  testWidgets('glass button, blur on: one BackdropFilter, glass fill, hairline', (tester) async {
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
    expect(_backdropFiltersUnder(tester, buttonKey), 1, reason: 'a lone glass button still blurs behind itself');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
    expect(_buttonHasHairline(tester, buttonKey), isTrue);
  });

  testWidgets('glass button, blur: false: no BackdropFilter, glass look kept', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: BetterPlayerControlButton(
              key: const Key('glass_button_noblur'),
              icon: Icons.play_arrow,
              label: 'Play',
              size: 56,
              glass: true,
              blur: false,
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    const buttonKey = Key('glass_button_noblur');
    expect(_backdropFiltersUnder(tester, buttonKey), 0, reason: 'the parent region does the blurring');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill, reason: 'fill must survive without the filter');
    expect(_buttonHasHairline(tester, buttonKey), isTrue, reason: 'hairline must survive without the filter');
  });

  testWidgets('shared region: three blur:false buttons, exactly one BackdropFilter', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: BetterPlayerSharedGlassBlur(
              key: const Key('shared_region'),
              borderRadius: BorderRadius.circular(36),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    BetterPlayerControlButton(
                      key: Key('region_button_$i'),
                      icon: Icons.play_arrow,
                      label: 'Button $i',
                      size: 56,
                      glass: true,
                      blur: false,
                      onPressed: () {},
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.descendant(of: find.byKey(const Key('shared_region')), matching: find.byType(BackdropFilter)),
      findsOneWidget,
      reason: 'one shared blur for the whole row, not one per button',
    );
    for (var i = 0; i < 3; i++) {
      final key = Key('region_button_$i');
      expect(_backdropFiltersUnder(tester, key), 0);
      expect(_buttonFill(tester, key), BetterPlayerColors.glassFill);
      expect(_buttonHasHairline(tester, key), isTrue);
    }
  });

  testWidgets('player transport cluster: buttons blur-free, one shared filter above', (tester) async {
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
      1,
      reason: 'exactly one shared blur above the whole transport cluster',
    );
  });

  testWidgets('player pill bar: pills blur-free, one shared filter above', (tester) async {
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
      1,
      reason: 'exactly one shared blur above the whole pill bar',
    );
  });
}
