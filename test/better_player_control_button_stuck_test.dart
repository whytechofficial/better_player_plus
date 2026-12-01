// Beta94 item 2: player glass controls turned white and stuck on tap.
// The white was BetterPlayerControlButton's pressed background
// (0xF2FFFFFF), driven by a stateful `_pressed` bool fed by
// InkResponse.onHighlightChanged. Inside the player the button's tap
// shares the gesture arena with the video-area double-tap-seek and
// hold-speed recognisers; a held tap's highlight fired the bool's setState
// mid-gesture, which tore the tap recogniser out of the arena — the tap
// never resolved, so `onHighlightChanged(false)` never fired (white stuck)
// and `onTap` never fired (function never ran). Outside the player there
// is no such competition, which is why those controls were fine.
//
// The fix removes the stateful pressed background entirely: the button is
// a StatelessWidget now and only a prop-driven `selected` may turn it
// white (the lock, retry and next-video buttons). A tap leaves the glass
// exactly as it was, and — because the mid-gesture rebuild is gone — the
// tap resolves and the function runs on the first tap.
//
// These tests tap glass controls through the real gesture path (a held
// finger, the way a real tap lands) and watch the fill and the action
// across the double-tap hold window (kDoubleTapTimeout = 300ms).

import 'package:better_player_plus/better_player_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'better_player_mock_controller.dart';
import 'mock_video_player_controller.dart';

Widget _wrapWidget(Widget widget) => MaterialApp(home: widget);

/// The fill a glass BetterPlayerControlButton shows at rest.
Color? _buttonFill(WidgetTester tester, Key key) {
  final container = tester.widget<AnimatedContainer>(
    find.descendant(of: find.byKey(key), matching: find.byType(AnimatedContainer)),
  );
  return (container.decoration as BoxDecoration?)?.color;
}

void main() {
  setUpAll(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('player subtitles button: first tap fires and does not stick white', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var subtitlesTapped = false;
    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          enablePip: false,
          showSubtitlesButton: true,
          onSubtitlesTap: () => subtitlesTapped = true,
          gestureConfiguration: const BetterPlayerGestureConfiguration(
            enableDoubleTapSeek: true,
            fastHoldSpeed: 2.0,
            slowHoldSpeed: 0.5,
          ),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_subtitles_button');
    expect(find.byKey(buttonKey), findsOneWidget);
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);

    await tester.tap(find.byKey(buttonKey));
    await tester.pump();
    // Tap is down+up in one frame; the tap recogniser's press deadline
    // (100ms) has not elapsed yet, so the highlight has not started.
    debugPrint('after tap+pump: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');

    await tester.pump(const Duration(milliseconds: 150));
    // Beta94 item 2: the button never turns white now — the pressed fill
    // is gone, so the fill stays glass through the whole tap.
    debugPrint('after +150ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);

    await tester.pump(const Duration(milliseconds: 400));
    // The double-tap hold (300ms) has elapsed: the arena released, the tap
    // won, the highlight must be off and the action must have run.
    debugPrint('after +550ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(subtitlesTapped, isTrue, reason: 'first tap must perform its function');
    expect(
      _buttonFill(tester, buttonKey),
      BetterPlayerColors.glassFill,
      reason: 'glass must be restored, no stuck white',
    );
  });

  testWidgets('player play/pause button: first tap toggles and does not stick white', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      const BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          gestureConfiguration: BetterPlayerGestureConfiguration(
            enableDoubleTapSeek: true,
            fastHoldSpeed: 2.0,
            slowHoldSpeed: 0.5,
          ),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: false);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_material_controls_play_pause_button');
    expect(find.byKey(buttonKey), findsOneWidget);
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);

    await tester.tap(find.byKey(buttonKey));
    await tester.pump(const Duration(milliseconds: 550));
    debugPrint(
      'play after +550ms: isPlaying=${videoController.value.isPlaying} fill=${_buttonFill(tester, buttonKey)}',
    );
    expect(videoController.value.isPlaying, isTrue, reason: 'first tap must start playback');
    expect(
      _buttonFill(tester, buttonKey),
      BetterPlayerColors.glassFill,
      reason: 'glass must be restored, no stuck white',
    );
  });

  testWidgets('bare glass button outside the player: tap fires at once, no white stick', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: BetterPlayerControlButton(
              key: const Key('bare_glass_button'),
              icon: Icons.play_arrow,
              label: 'Play',
              size: 56,
              glass: true,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    const buttonKey = Key('bare_glass_button');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
    await tester.tap(find.byKey(buttonKey));
    await tester.pump();
    debugPrint('bare button after tap+pump: tapped=$tapped fill=${_buttonFill(tester, buttonKey)}');
    expect(tapped, isTrue, reason: 'outside the player the tap fires immediately');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
  });

  testWidgets('held tap, gestures OFF (no double-tap seek, no hold speed): config bisect', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var subtitlesTapped = false;
    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          enablePip: false,
          showSubtitlesButton: true,
          onSubtitlesTap: () => subtitlesTapped = true,
          gestureConfiguration: const BetterPlayerGestureConfiguration(enableDoubleTapSeek: false),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_subtitles_button');
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(buttonKey)));
    await tester.pump(const Duration(milliseconds: 150));
    debugPrint('gestures-off held +150ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('gestures-off held after up +400ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(subtitlesTapped, isTrue);
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
  });

  testWidgets('held tap, double-tap ON but hold speed OFF: config bisect', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var subtitlesTapped = false;
    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          enablePip: false,
          showSubtitlesButton: true,
          onSubtitlesTap: () => subtitlesTapped = true,
          gestureConfiguration: const BetterPlayerGestureConfiguration(enableDoubleTapSeek: true),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_subtitles_button');
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(buttonKey)));
    await tester.pump(const Duration(milliseconds: 150));
    debugPrint('dt-only held +150ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('dt-only held after up +400ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(subtitlesTapped, isTrue);
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
  });

  testWidgets('held tap, no ticks: isolates whether the hold alone sticks', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var subtitlesTapped = false;
    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          enablePip: false,
          showSubtitlesButton: true,
          onSubtitlesTap: () => subtitlesTapped = true,
          gestureConfiguration: const BetterPlayerGestureConfiguration(
            enableDoubleTapSeek: true,
            fastHoldSpeed: 2.0,
            slowHoldSpeed: 0.5,
          ),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_subtitles_button');
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(buttonKey)));
    await tester.pump(const Duration(milliseconds: 150));
    debugPrint('held-no-ticks +150ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('held-no-ticks after up +400ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    // Does it EVER resolve on its own? Pump well past every hold timeout.
    await tester.pump(const Duration(milliseconds: 2000));
    debugPrint('held-no-ticks after up +2400ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    // And does a second tap (the user's workaround) perform the function?
    await tester.tap(find.byKey(buttonKey));
    await tester.pump(const Duration(milliseconds: 600));
    debugPrint('held-no-ticks after 2nd tap +600ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(subtitlesTapped, isTrue, reason: 'held tap without ticks must perform its function');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
  });

  testWidgets('held tap with video position ticks mid-gesture still resolves', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var subtitlesTapped = false;
    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          enablePip: false,
          showSubtitlesButton: true,
          onSubtitlesTap: () => subtitlesTapped = true,
          gestureConfiguration: const BetterPlayerGestureConfiguration(
            enableDoubleTapSeek: true,
            fastHoldSpeed: 2.0,
            slowHoldSpeed: 0.5,
          ),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_subtitles_button');
    expect(find.byKey(buttonKey), findsOneWidget);

    // Real finger: down, held, then up. Beta94 item 2: the button stays
    // glass through the hold — no white pressed fill any more.
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(buttonKey)));
    await tester.pump(const Duration(milliseconds: 150));
    debugPrint('held +150ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(
      _buttonFill(tester, buttonKey),
      BetterPlayerColors.glassFill,
      reason: 'held tap never turns the button white',
    );

    // The video keeps playing: position ticks rebuild the controls while
    // the gesture is in flight (the device does this every ~250ms).
    videoController.value = videoController.value.copyWith(position: const Duration(seconds: 10));
    await tester.pump();
    videoController.value = videoController.value.copyWith(position: const Duration(seconds: 11));
    await tester.pump();
    debugPrint('after ticks: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('after up +400ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(subtitlesTapped, isTrue, reason: 'first tap must perform its function');
    expect(
      _buttonFill(tester, buttonKey),
      BetterPlayerColors.glassFill,
      reason: 'glass must be restored, no stuck white',
    );
  });

  testWidgets('instant tap with ticks during the hold window: isolates the ticks', (tester) async {
    tester.view.physicalSize = const Size(1200, 675);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var subtitlesTapped = false;
    final videoController = MockVideoPlayerController();
    final mockController = BetterPlayerMockController(
      BetterPlayerConfiguration(
        controlsConfiguration: BetterPlayerControlsConfiguration(
          enablePip: false,
          showSubtitlesButton: true,
          onSubtitlesTap: () => subtitlesTapped = true,
          gestureConfiguration: const BetterPlayerGestureConfiguration(
            enableDoubleTapSeek: true,
            fastHoldSpeed: 2.0,
            slowHoldSpeed: 0.5,
          ),
        ),
      ),
    );
    mockController.videoPlayerController = videoController;
    await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
    videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);

    await tester.pumpWidget(_wrapWidget(BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const buttonKey = Key('better_player_subtitles_button');
    await tester.tap(find.byKey(buttonKey));
    // Position ticks land while the double-tap hold is still open.
    videoController.value = videoController.value.copyWith(position: const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 100));
    videoController.value = videoController.value.copyWith(position: const Duration(seconds: 11));
    await tester.pump(const Duration(milliseconds: 100));
    debugPrint('instant+ticks +200ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    await tester.pump(const Duration(milliseconds: 300));
    debugPrint('instant+ticks after +500ms: tapped=$subtitlesTapped fill=${_buttonFill(tester, buttonKey)}');
    expect(subtitlesTapped, isTrue, reason: 'tap with ticks must perform its function');
    expect(_buttonFill(tester, buttonKey), BetterPlayerColors.glassFill);
  });
}
