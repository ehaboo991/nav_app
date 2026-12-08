// lib/services/location_service.dart
//
// pubspec.yaml:  geolocator: ^13.0.0  (أو آخر إصدار)

import 'dart:async';

import 'package:geolocator/geolocator.dart';

enum LocationFailure {
  none,
  serviceDisabled, // الـ GPS مطفي بالجهاز
  denied, // المستخدم رفض الصلاحية هالمرة
  deniedForever, // لازم يفعّلها من إعدادات التطبيق
  timeout,
  outsideCampus, // الموقع خارج حدود الخريطة
  error,
}

class LocationResult {
  final Position? position;
  final LocationFailure failure;

  const LocationResult({this.position, this.failure = LocationFailure.none});

  bool get ok => position != null;
}

class LocationService {
  LocationService._();

  /// يفحص الـ GPS والصلاحية، ويطلبها من المستخدم إذا لزم.
  static Future<LocationFailure> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationFailure.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      return LocationFailure.denied;
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationFailure.deniedForever;
    }
    return LocationFailure.none;
  }

  /// موقع حالي لمرة وحدة.
  static Future<LocationResult> getCurrent() async {
    final perm = await ensurePermission();
    if (perm != LocationFailure.none) {
      return LocationResult(failure: perm);
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LocationResult(position: pos);
    } on TimeoutException {
      return const LocationResult(failure: LocationFailure.timeout);
    } catch (_) {
      return const LocationResult(failure: LocationFailure.error);
    }
  }

  /// تحديثات مستمرة (للنقطة الزرقاء أثناء الملاحة).
  static Stream<Position> watch() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 3, // متر
      ),
    );
  }

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
}