import 'package:flutter/services.dart';

/// The fullscreen orientation for a landscape video, by lock state.
///
/// Flutter's [landscapeLeft, landscapeRight] pair maps to Android's
/// userLandscape, which honours the system auto-rotate setting: with it
/// off, a 180° turn does nothing and the video sits upside down. An
/// unlocked player must follow the sensor instead, so it asks the
/// platform for sensor landscape; a locked player stays on the pair and
/// does not move. Wherever the platform cannot do sensor landscape, the
/// pair is used, which is today's behaviour.
class FullscreenOrientation {
  /// The platform channel the Android plugin answers on.
  static const MethodChannel _channel =
      MethodChannel('better_player_plus/orientation');

  /// Applies the fullscreen orientation for a landscape video.
  static Future<void> applyLandscape({required bool locked}) async {
    const pair = <DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ];
    if (locked) {
      await SystemChrome.setPreferredOrientations(pair);
      return;
    }
    try {
      final applied =
          await _channel.invokeMethod<bool>('setSensorLandscape') ?? false;
      if (!applied) {
        await SystemChrome.setPreferredOrientations(pair);
      }
    } catch (_) {
      await SystemChrome.setPreferredOrientations(pair);
    }
  }
}
