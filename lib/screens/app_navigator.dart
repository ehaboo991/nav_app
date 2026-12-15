import 'package:flutter/material.dart';

import 'campus_map_screen.dart';
import 'map_viewer_screen.dart';
import 'schedule_data.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// هل المبنى هو كلية IT؟ (الوحيدة اللي إلها مخطط داخلي)
bool hasIndoorMap(Lecture l) => l.buildingName.contains('تكنولوجيا المعلومات');

void navigateToLecture(Lecture l) {
  final room = l.room.trim();
  final Widget screen = hasIndoorMap(l) && room.isNotEmpty
      // خريطة الجامعة للمشي للكلية، وبعدها زر "ادخل الكلية" للمخطط الداخلي
      ? CampusMapScreen(
          initialDestination: l.buildingName,
          indoorRoom: room,
        )
      : MapViewerScreen(
          destination: l.buildingName,
          buildingNumber: l.building,
        );
  appNavigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => screen));
}

void openLectureById(String id) {
  final l = ScheduleStore.lectures.value.where((x) => x.id == id).firstOrNull;
  if (l != null) navigateToLecture(l);
}