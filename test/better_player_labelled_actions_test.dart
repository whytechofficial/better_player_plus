// Beta108 item 4 (Aadil, Nov 26): the seven bottom-row actions of a
// series episode are labelled pills again, not icon-only circles.
//
// The cause (verified from the code and measured): _actionRow's
// all-or-nothing labelled gate added label + 22 + 8 + 28 + 8 = label +
// 66 per action — a second 8dp gap the button never renders — while a
// real labelled pill is label + 28 (padding) + 22 (icon) + 8 (gap) =
// label + 58, plus the 2dp glass hairline. Measured on Roboto Bold 14
// the old formula overestimated by ~5dp per action, 35dp across the
// episode row: it wanted ~901dp where the landscape row has ~867dp
// on a ~915dp screen, so the gate flipped false and ALL labels
// vanished. Movies carry six actions, so they still showed pills —
// that is the "before" he remembered (Monster). Beta108 corrects the
// formula to the real chrome ([BetterPlayerControlButton
// .labelledChromeWidth] = 54dp: 12dp padding each side + 22dp icon +
// 6dp gap + 1dp hairline each side), tightens the pill padding
// 14→12 and the icon–label gap 8→6, and shortens the longest
// fork-owned label ('Next episode' → 'Next'). The episode row now
// wants ~764dp at 1.0x — ~103dp of margin on that screen — and the
// gate stays the safety valve for narrow screens and large text.
//
// A note on the test font: flutter_test measures text with a
// fixed-width test font — these seven labels measure 798dp there,
// against 385.6dp in Roboto Bold 14 on device (~2.07x). The
// 915dp test below therefore clamps the text scale to 0.5, which
// brings the measured widths to device scale (798 × 0.5 = 399dp,
// against Roboto's 386dp); the gate reads the same scaler the text
// renders with, so the decision it makes is the device's decision.
// The chrome test measures the pill against a TextPainter directly,
// so it needs no scaling.
//
// Beta111 item 4 (Aadil, Nov 27): the gate was all-or-nothing at
// 14sp, and the fullscreen episode row flipped to circles on his
// phone even though the pills were only a few dp over — the beta108
// maths assumed Roboto Bold 14, but the app renders the labels in
// FigtreeSB (measured: 396.2dp for the seven labels, ~11dp over
// Roboto), and any text scale above ~1.2 pushes the row over too.
// The gate now steps the label size down (14 → 13 → 12) and takes
// the largest size that fits, so the row stays labelled pills;
// circles remain the last resort for truly narrow screens. The
// 790dp test below pins the step-down: at the clamped 0.5 scale the
// row wants 777dp at 14sp against 742dp available, 748dp at 13sp,
// 720dp at 12sp — so it lands on 12sp pills, not circles.

import 'package:better_player_plus/better_player_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'better_player_mock_controller.dart';
import 'mock_video_player_controller.dart';

/// The real episode configuration: speed, lock, the app's
/// "Switch Provider" quickAction, episodes, subtitles, quality and
/// next episode — seven actions, the row that went all circles.
Future<BetterPlayerMockController> _episodeController() async {
  final videoController = MockVideoPlayerController();
  final mockController = BetterPlayerMockController(
    BetterPlayerConfiguration(
      controlsConfiguration: BetterPlayerControlsConfiguration(
        enablePlaybackSpeed: true,
        showSubtitlesButton: true,
        showQualitiesButton: true,
        enableEpisodeSelection: true,
        onEpisodeListTap: () {},
        onNextEpisodeTap: () {},
        quickActions: [
          BetterPlayerOverflowMenuItem(PhosphorIcons.arrowsLeftRight(), 'Switch Provider', () {}),
        ],
      ),
    ),
  );
  mockController.videoPlayerController = videoController;
  await mockController.setupDataSource(BetterPlayerDataSource.network('https://example.com/video.mp4'));
  videoController.value = VideoPlayerValue(duration: const Duration(minutes: 2), isPlaying: true);
  return mockController;
}

BetterPlayerControlButton _actionButton(WidgetTester tester, String label) => tester.widget<BetterPlayerControlButton>(
  find.byWidgetPredicate((widget) => widget is BetterPlayerControlButton && widget.label == label),
);

void main() {
  setUpAll(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets('episode row: seven labelled pills on a ~915dp landscape screen', (tester) async {
    tester.view.physicalSize = const Size(915, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockController = await _episodeController();
    await tester.pumpWidget(
      MaterialApp(
        // See the file doc: the test font measures ~2x Roboto, so the
        // text scale is clamped to 0.5 to put device-like widths in
        // front of the labelled gate.
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.5,
          maxScaleFactor: 0.5,
          child: BetterPlayer(controller: mockController),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    const labels = ['Speed (1x)', 'Lock', 'Switch Provider', 'Episodes', 'Subtitles', 'Quality', 'Next'];
    for (final label in labels) {
      final button = _actionButton(tester, label);
      expect(button.showLabel, isTrue, reason: '$label is a labelled pill, not an icon-only circle');
      expect(find.text(label), findsOneWidget, reason: '$label is written on its pill');
      final size = tester.getSize(find.byWidget(button));
      expect(size.width, greaterThan(size.height), reason: '$label pill is wider than tall');
    }
    // Centre and top-corner buttons correctly stay circles.
    for (final key in const [
      Key('better_player_material_controls_play_pause_button'),
      Key('better_player_material_controls_skip_back_button'),
      Key('better_player_material_controls_skip_forward_button'),
      Key('better_player_fullscreen_button'),
    ]) {
      expect(
        tester.widget<BetterPlayerControlButton>(find.byKey(key)).showLabel,
        isFalse,
        reason: '$key stays an icon-only circle',
      );
    }
  });

  testWidgets('tight row: the labels step down instead of going circles', (tester) async {
    // A 790dp landscape screen: the row has 742dp after the bar's
    // 24dp side padding. At the clamped 0.5 scale the seven labels
    // want 777dp at 14sp and 748dp at 13sp — both over — and 720dp at
    // 12sp, so the gate lands on 12sp pills instead of circles.
    tester.view.physicalSize = const Size(790, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockController = await _episodeController();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.5,
          maxScaleFactor: 0.5,
          child: BetterPlayer(controller: mockController),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    const labels = ['Speed (1x)', 'Lock', 'Switch Provider', 'Episodes', 'Subtitles', 'Quality', 'Next'];
    for (final label in labels) {
      final button = _actionButton(tester, label);
      expect(button.showLabel, isTrue, reason: '$label stays a labelled pill, stepped down, not a circle');
      expect(button.labelStyle?.fontSize, 12, reason: '$label renders at the stepped-down 12sp');
      expect(find.text(label), findsOneWidget, reason: '$label is written on its pill');
      final size = tester.getSize(find.byWidget(button));
      expect(size.width, greaterThan(size.height), reason: '$label pill is wider than tall');
    }
  });

  testWidgets('narrow viewport: the gate falls back to icon-only circles', (tester) async {
    tester.view.physicalSize = const Size(700, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockController = await _episodeController();
    await tester.pumpWidget(MaterialApp(home: BetterPlayer(controller: mockController)));
    await tester.pump(const Duration(milliseconds: 250));

    const labels = ['Speed (1x)', 'Lock', 'Switch Provider', 'Episodes', 'Subtitles', 'Quality', 'Next'];
    for (final label in labels) {
      final button = _actionButton(tester, label);
      expect(button.showLabel, isFalse, reason: '$label falls back to a circle when the row cannot fit the pills');
      final size = tester.getSize(find.byWidget(button));
      expect(size.width, 44, reason: '$label circle is the 44dp button');
      expect(size.height, 44);
    }
    // The labels are gone from the row (they survive only as tooltips).
    expect(find.text('Switch Provider'), findsNothing);
    expect(find.text('Episodes'), findsNothing);
  });

  testWidgets('labelled pill width is its label plus its 54dp chrome', (tester) async {
    const labelStyle = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.2);
    const label = 'Switch Provider';
    final painter = TextPainter(
      text: const TextSpan(text: label, style: labelStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final labelWidth = painter.width;
    painter.dispose();

    // The chrome the gate adds: 12dp padding each side + the 22dp
    // icon + the 6dp icon–label gap + the 1dp glass hairline each side.
    expect(BetterPlayerControlButton.labelledChromeWidth, 54);

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: BetterPlayerControlButton(
              key: const Key('chrome_pill'),
              icon: Icons.swap_horiz,
              label: label,
              labelStyle: labelStyle,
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

    final rendered = tester.getSize(find.byKey(const Key('chrome_pill'))).width;
    // Within a few dp: the test font renders a hair wider than the
    // TextPainter measures (bare 'Lock' renders 57dp against a
    // measured 56dp; the 15-char label here renders 3.75dp wide of
    // its measured width, ~0.25dp per char), and the gate's own
    // painter is the measured one. On device the painter and the
    // render use the same font, so they agree exactly.
    expect(rendered, closeTo(labelWidth + BetterPlayerControlButton.labelledChromeWidth, 5));
  });

  test('next-episode label is the short Next', () {
    expect(const BetterPlayerControlsStrings().nextEpisode, 'Next');
  });
}
