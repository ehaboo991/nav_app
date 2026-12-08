// lib/user_location.dart  (بدل الملف القديم اللي فيه userLocationNotifier)

import 'dart:async';

import 'package:flutter/material.dart';

import 'location service.dart'; // عدّل المسار حسب مشروعك

// ───────────────────────── الحالة (نفس القديم + إضافات) ─────────────────────────

/// موقع المستخدم على الخريطة، نسبة من عرض وارتفاع الصورة (x و y من 0 لـ 1)،
/// أو null إذا ما تحدد.
final ValueNotifier<Offset?> userLocationNotifier =
    ValueNotifier<Offset?>(null);

/// true = الخريطة بوضع "حدد مكانك": الضغط على أي نقطة بيثبّت موقعك فيها.
final ValueNotifier<bool> pickLocationMode = ValueNotifier<bool>(false);

enum LocationSource { none, manual, auto }

/// مصدر الموقع الحالي: يدوي أو تلقائي (GPS).
final ValueNotifier<LocationSource> locationSourceNotifier =
    ValueNotifier<LocationSource>(LocationSource.none);

/// true أثناء ما التطبيق عم يجيب الموقع (لعرض مؤشر تحميل).
final ValueNotifier<bool> isLocatingNotifier = ValueNotifier<bool>(false);

// ───────────────────────── تحويل GPS → إحداثيات الخريطة ─────────────────────────

class MapGeoRef {
  MapGeoRef._();

  // نقطتين معروفتين: إحداثياتهم الحقيقية + مكانهم على صورة الخريطة (0..1).
  // TODO: عبّيهم بقيمك. الأفضل نقطتين متباعدتين (فوق يسار وتحت يمين).
  // نقطة 1
  static const double lat1 = 0, lng1 = 0, x1 = 0, y1 = 0;
  // نقطة 2
  static const double lat2 = 0, lng2 = 0, x2 = 1, y2 = 1;

  static bool get isCalibrated => lat1 != lat2 && lng1 != lng2;

  /// ترجع null إذا الموقع برّا الخريطة (يعني برّا الحرم).
  /// (الصورة لازم تكون متجهة للشمال بدون دوران)
  static Offset? toMapOffset(double lat, double lng) {
    if (!isCalibrated) return null;
    final x = x1 + (lng - lng1) * (x2 - x1) / (lng2 - lng1);
    final y = y1 + (lat - lat1) * (y2 - y1) / (lat2 - lat1);
    if (x < 0 || x > 1 || y < 0 || y > 1) return null;
    return Offset(x, y);
  }
}

// ───────────────────────── التحكم ─────────────────────────

/// نادِها لما المستخدم يضغط "موقعي الحالي" / "جدد موقعك".
/// ترجع LocationFailure.none إذا نجحت، وإلا سبب الفشل، وبتحوّل الخريطة
/// تلقائياً للاختيار اليدوي عند الفشل.
Future<LocationFailure> detectMyLocation() async {
  isLocatingNotifier.value = true;
  try {
    final r = await LocationService.getCurrent();
    final pos = r.position;
    if (pos == null) {
      pickLocationMode.value = true;
      return r.failure;
    }

    final o = MapGeoRef.toMapOffset(pos.latitude, pos.longitude);
    if (o == null) {
      pickLocationMode.value = true;
      return LocationFailure.outsideCampus;
    }

    userLocationNotifier.value = o;
    locationSourceNotifier.value = LocationSource.auto;
    pickLocationMode.value = false;
    return LocationFailure.none;
  } finally {
    isLocatingNotifier.value = false;
  }
}

/// استخدمها بدل ما تكتب userLocationNotifier.value مباشرة عند الضغط على الخريطة.
void setManualLocation(Offset o) {
  stopLiveTracking(); // الاختيار اليدوي بيوقف التتبع التلقائي
  userLocationNotifier.value = o;
  locationSourceNotifier.value = LocationSource.manual;
  pickLocationMode.value = false;
}

void clearUserLocation() {
  stopLiveTracking();
  userLocationNotifier.value = null;
  locationSourceNotifier.value = LocationSource.none;
}

// ───────────────────────── تتبع مستمر (اختياري، أثناء الملاحة) ─────────────────────────

StreamSubscription? _liveSub;

void startLiveTracking() {
  _liveSub?.cancel();
  _liveSub = LocationService.watch().listen((p) {
    if (locationSourceNotifier.value != LocationSource.auto) return;
    final o = MapGeoRef.toMapOffset(p.latitude, p.longitude);
    if (o != null) userLocationNotifier.value = o;
  });
}

void stopLiveTracking() {
  _liveSub?.cancel();
  _liveSub = null;
}

/// رسالة جاهزة للمستخدم حسب سبب الفشل.
String locationFailureMessage(LocationFailure f) {
  switch (f) {
    case LocationFailure.serviceDisabled:
      return 'خدمة الموقع مطفية. فعّلها أو حدد مكانك على الخريطة.';
    case LocationFailure.denied:
      return 'ما تم السماح بالوصول للموقع. حدد مكانك على الخريطة.';
    case LocationFailure.deniedForever:
      return 'صلاحية الموقع مرفوضة. فعّلها من إعدادات التطبيق أو حدد مكانك يدوياً.';
    case LocationFailure.timeout:
      return 'تعذر تحديد موقعك بالوقت المناسب. حدد مكانك على الخريطة.';
    case LocationFailure.outsideCampus:
      return 'يبدو إنك خارج الحرم. حدد نقطة البداية على الخريطة.';
    case LocationFailure.error:
      return 'صار خطأ بتحديد الموقع. حدد مكانك على الخريطة.';
    case LocationFailure.none:
      return '';
  }
}