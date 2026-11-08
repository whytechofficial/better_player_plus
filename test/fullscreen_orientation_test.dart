import 'package:better_player_plus/src/core/fullscreen_orientation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const orientationChannel = MethodChannel('better_player_plus/orientation');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final orientationCalls = <MethodCall>[];
  final platformCalls = <MethodCall>[];

  setUp(() {
    orientationCalls.clear();
    platformCalls.clear();
    messenger.setMockMethodCallHandler(orientationChannel, (call) async {
      orientationCalls.add(call);
      return true;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(orientationChannel, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('unlocked asks the platform for sensor landscape', () async {
    await FullscreenOrientation.applyLandscape(locked: false);

    expect(
      orientationCalls.map((call) => call.method),
      ['setSensorLandscape'],
    );
    expect(platformCalls, isEmpty);
  });

  test('locked falls back to the landscape pair', () async {
    await FullscreenOrientation.applyLandscape(locked: true);

    expect(orientationCalls, isEmpty);
    expect(platformCalls, hasLength(1));
    expect(
      platformCalls.single.method,
      'SystemChrome.setPreferredOrientations',
    );
    expect(platformCalls.single.arguments, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
  });

  test('a missing platform channel falls back to the pair', () async {
    messenger.setMockMethodCallHandler(orientationChannel, null);

    await FullscreenOrientation.applyLandscape(locked: false);

    expect(platformCalls, hasLength(1));
    expect(
      platformCalls.single.method,
      'SystemChrome.setPreferredOrientations',
    );
    expect(platformCalls.single.arguments, [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
  });

  test('a declined platform call falls back to the pair', () async {
    messenger.setMockMethodCallHandler(orientationChannel, (call) async {
      orientationCalls.add(call);
      return false;
    });

    await FullscreenOrientation.applyLandscape(locked: false);

    expect(
      orientationCalls.map((call) => call.method),
      ['setSensorLandscape'],
    );
    expect(platformCalls, hasLength(1));
    expect(
      platformCalls.single.method,
      'SystemChrome.setPreferredOrientations',
    );
  });
}
