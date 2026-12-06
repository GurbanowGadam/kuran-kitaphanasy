import 'package:flutter/services.dart';

const _channel = MethodChannel('tm.kuran.kitaphanasy/vibration');

/// End of a tesbih round: a double pulse through Android's vibrator (see
/// MainActivity). Elsewhere, or if that fails, the strongest haptic Flutter
/// offers.
Future<void> roundDoneVibration() async {
  try {
    if (await _channel.invokeMethod<bool>('roundDone') == true) return;
  } on MissingPluginException {
    // Tests, web, iOS.
  } on PlatformException {
    // No vibrator service: fall back below.
  }
  await HapticFeedback.heavyImpact();
}
