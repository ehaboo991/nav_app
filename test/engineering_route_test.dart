import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nav_app/indoor/astar.dart';
import 'package:nav_app/indoor/indoor_models.dart';

/// فحص خريطة كلية الهندسة
void main() {
  late IndoorMap map;

  setUpAll(() {
    map = IndoorMap.fromJsonString(
        File('assets/maps/engineering.json').readAsStringSync());
  });

  test('الطوابق وصورها موجودة', () {
    expect(map.floors.map((f) => f.level), [-1, 0, 1, 2]);
    for (final f in map.floors) {
      expect(File(f.image!).existsSync(), isTrue, reason: f.image);
    }
    expect(map.hasElevator, isFalse);
  });

  test('كل الوصلات رايح جاي ولنقاط موجودة', () {
    for (final n in map.nodes.values) {
      for (final e in n.edges) {
        final back = map.nodes[e.to]!.edges.where((b) => b.to == n.id);
        expect(back.single.distance, e.distance, reason: '${n.id} → ${e.to}');
      }
    }
  });

  test('في طريق بين كل مكانين، وما بيمر من جوا قاعة', () {
    for (final a in map.destinations) {
      for (final b in map.destinations) {
        final r = findRoute(map, a.id, b.id);
        expect(r, isNotNull, reason: '${a.id} → ${b.id}');
        if (r!.nodes.length < 3) continue;
        final middle = r.nodes.sublist(1, r.nodes.length - 1);
        expect(middle.where((n) => n.isDestination && n.type != 'entrance'),
            isEmpty,
            reason: '${a.id} → ${b.id}');
      }
    }
  });

  test('من المدخل الرئيسي للطابق الثالث وللتسوية بالدرج', () {
    final up = findRoute(map, 'f0_e1', 'f2_p1', avoidElevator: true)!;
    expect(up.floors, [0, 1, 2]);
    final down = findRoute(map, 'f0_e1', 'fb_p1', avoidElevator: true)!;
    expect(down.floors, [0, -1]);
  });
}
