import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nav_app/indoor/astar.dart';
import 'package:nav_app/indoor/indoor_models.dart';

/// Dijkstra عادي بدون تقدير، عشان نتأكد إنه A* بيرجع نفس الأقصر
double? dijkstra(IndoorMap map, String s, String t) {
  final dist = <String, double>{s: 0};
  final done = <String>{};
  while (true) {
    String? u;
    for (final e in dist.entries) {
      if (!done.contains(e.key) && (u == null || e.value < dist[u]!)) u = e.key;
    }
    if (u == null) return null;
    if (u == t) return dist[t];
    done.add(u);
    for (final e in map.nodes[u]!.edges) {
      final c = dist[u]! + e.distance;
      if (c < (dist[e.to] ?? double.infinity)) dist[e.to] = c;
    }
  }
}

void main() {
  late IndoorMap map;
  String id(String name) =>
      map.destinations.firstWhere((n) => n.name == name).id;

  setUpAll(() {
    map = IndoorMap.fromJsonString(
        File('assets/maps/it_college.json').readAsStringSync());
  });

  test('الخريطة بتتحمل', () {
    expect(map.floors.map((f) => f.level), [0, 1, 2, 3]);
    expect(map.nodes.length, 243);
    expect(map.destinations.length, 87);
  });

  test('نفس الطابق: المدخل لقاعة 101', () {
    final r = findRoute(map, 'f0_ent1', id('قاعه 101'))!;
    expect(r.distance, closeTo(31.5, 1e-6));
    expect(r.floors, [0]);
  });

  test('طابقين بالدرج: المدخل لقاعة 203', () {
    final r = findRoute(map, 'f0_ent1', id('قاعه 203'))!;
    expect(r.distance, closeTo(99.7, 1e-6));
    expect(r.floors, [0, 1]);
    expect(r.steps().map((s) => s.text),
        contains('اطلع على الدرج لـ الطابق الثاني'));
  });

  test('كل الطوابق بالمصعد بخطوة وحدة', () {
    final r = findRoute(map, 'f0_ent2', id('مكتب العميد'))!;
    expect(r.distance, closeTo(101.5, 1e-6));
    expect(r.floors, [0, 1, 2, 3]);
    final ups = r.steps().where((s) => s.kind == StepKind.up).toList();
    expect(ups.single.text, 'خذ المصعد لـ الطابق الرابع');
    expect(r.steps().last.text, 'وصلت: مكتب العميد');
  });

  test('النزول', () {
    final r = findRoute(map, id('مكتب د. اسماء النوايسه'), 'f0_ent3')!;
    expect(r.distance, closeTo(66.7, 1e-6));
    expect(r.steps().where((s) => s.kind == StepKind.down).length, 1);
  });

  test('بدون درج: بيروح بالمصعد', () {
    final r = findRoute(map, 'f0_ent1', id('قاعه 203'), avoidStairs: true)!;
    expect(r.distance, closeTo(131.3, 1e-6));
    expect(r.nodes.where((n) => n.type == 'stairs'), isEmpty);
  });

  test('البداية نفس الوجهة', () {
    final r = findRoute(map, 'f0_ent1', 'f0_ent1')!;
    expect(r.nodes.length, 1);
    expect(r.distance, 0);
  });

  test('عقدة مش موجودة', () {
    expect(findRoute(map, 'f0_ent1', 'xxx'), isNull);
  });

  test('A* بيطلع نفس أقصر مسافة زي Dijkstra لكل الأزواج', () {
    final ids = map.destinations.map((n) => n.id).toList();
    for (final a in ids) {
      for (final b in ids) {
        final r = findRoute(map, a, b);
        expect(r?.distance, closeTo(dijkstra(map, a, b)!, 1e-6),
            reason: '$a → $b');
      }
    }
  });

  test('ربط الأسماء من شاشة الكلية', () {
    expect(map.findByName('it-smart 101')?.name, 'قاعه 101');
    expect(map.findByName('قاعة 203')?.name, 'قاعه 203');
    expect(map.findByName('it-lab 04')?.name, 'مختبر 4');
    expect(map.findByName('مكتب العميد')?.floor, 3);
  });

  test('الطابق الرابع: مكاتب الدكاترة', () {
    expect(map.search('النوايسه').single.floor, 3);
    expect(map.findByName('ديوان الكلية')?.floor, 3);
    final r = findRoute(map, 'f3_stairsB', id('مكتب د. اسماء النوايسه'))!;
    expect(r.nodes.where((n) => n.isDestination).length, 1);
    // ما بيمر من جوا مكتب ثاني
    for (final a in map.destinations.where((n) => n.floor == 3)) {
      final r = findRoute(map, 'f3_stairsA', a.id)!;
      final middle = r.nodes.sublist(1, r.nodes.length - 1);
      expect(middle.where((n) => n.isDestination), isEmpty, reason: a.id);
    }
  });

  test('البحث', () {
    expect(map.search('203').map((n) => n.name), ['قاعه 203']);
    expect(map.search('مدخل').length, 4);
  });
}
