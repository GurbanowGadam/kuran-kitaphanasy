import 'package:flutter/services.dart';

enum LocationPermission { granted, denied, blocked, unavailable }

enum LocationFailure { denied, off, timeout, unavailable }

class LocationException implements Exception {
  const LocationException(this.failure);
  final LocationFailure failure;
}

/// An approximate position of the phone, read only when asked.
abstract interface class DeviceLocation {
  Future<LocationPermission> status();

  /// Shows the system permission dialog (Android does nothing when the
  /// user chose "don't ask again": the result is then [blocked]).
  Future<LocationPermission> request();

  /// Throws [LocationException].
  Future<({double latitude, double longitude})> current();

  /// The app's page in the phone settings, to allow location by hand.
  Future<void> openSettings();
}

/// Android's own LocationManager through MainActivity (no Play Services).
/// Other platforms report [LocationPermission.unavailable].
class ChannelDeviceLocation implements DeviceLocation {
  static const _channel = MethodChannel('tm.kuran.kitaphanasy/location');

  LocationPermission _parse(Object? v) => switch (v) {
    'granted' => LocationPermission.granted,
    'blocked' => LocationPermission.blocked,
    'denied' => LocationPermission.denied,
    _ => LocationPermission.unavailable,
  };

  Future<LocationPermission> _call(String method) async {
    try {
      return _parse(await _channel.invokeMethod<String>(method));
    } on MissingPluginException {
      return LocationPermission.unavailable;
    } on PlatformException {
      return LocationPermission.unavailable;
    }
  }

  @override
  Future<LocationPermission> status() => _call('status');

  @override
  Future<LocationPermission> request() => _call('request');

  @override
  Future<({double latitude, double longitude})> current() async {
    try {
      final r = await _channel.invokeMapMethod<String, Object?>('current');
      final lat = r?['lat'], lon = r?['lon'];
      if (lat is! num || lon is! num) {
        throw const LocationException(LocationFailure.timeout);
      }
      return (latitude: lat.toDouble(), longitude: lon.toDouble());
    } on MissingPluginException {
      throw const LocationException(LocationFailure.unavailable);
    } on PlatformException catch (e) {
      throw LocationException(switch (e.code) {
        'denied' => LocationFailure.denied,
        'off' => LocationFailure.off,
        _ => LocationFailure.timeout,
      });
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<bool>('openSettings');
    } catch (_) {}
  }
}

/// Tests and platforms without location: never asks, never finds.
class NoDeviceLocation implements DeviceLocation {
  const NoDeviceLocation();
  @override
  Future<LocationPermission> status() async => LocationPermission.unavailable;
  @override
  Future<LocationPermission> request() async => LocationPermission.unavailable;
  @override
  Future<({double latitude, double longitude})> current() async =>
      throw const LocationException(LocationFailure.unavailable);
  @override
  Future<void> openSettings() async {}
}
