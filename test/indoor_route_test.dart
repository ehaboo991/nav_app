import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nav_app/indoor/astar.dart';
import 'package:nav_app/indoor/indoor_models.dart';

/// Dijkstra ╪╣╪º╪»┘è ╪¿╪»┘ê┘å ╪¬┘é╪»┘è╪▒╪î ╪╣╪┤╪º┘å ┘å╪¬╪ú┘â╪» ╪Ñ┘å┘ç A* ╪¿┘è╪▒╪¼╪╣ ┘å┘ü╪│ ╪º┘ä╪ú┘é╪╡╪▒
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

  test('╪º┘ä╪«╪▒┘è╪╖╪⌐ ╪¿╪¬╪¬╪¡┘à┘ä', () {
    expect(map.floors.map((f) => f.level), [0, 1, 2, 3]);
    expect(map.nodes.length, 185);
    expect(map.destinations.length, 81);
  });

  test('┘å┘ü╪│ ╪º┘ä╪╖╪º╪¿┘é: ╪º┘ä┘à╪»╪«┘ä ┘ä┘é╪º╪╣╪⌐ 101', () {
    final r = findRoute(map, 'f0_ent1', id('┘é╪º╪╣┘ç 101'))!;
    expect(r.distance, closeTo(31.5, 1e-6));
    expect(r.floors, [0]);
  });

  test('╪╖╪º╪¿┘é┘è┘å ╪¿╪º┘ä╪»╪▒╪¼: ╪º┘ä┘à╪»╪«┘ä ┘ä┘é╪º╪╣╪⌐ 203', () {
    final r = findRoute(map, 'f0_ent1', id('┘é╪º╪╣┘ç 203'))!;
    expect(r.distance, closeTo(99.7, 1e-6));
    expect(r.floors, [0, 1]);
    expect(r.steps().map((s) => s.text),
        contains('╪º╪╖┘ä╪╣ ╪╣┘ä┘ë ╪º┘ä╪»╪▒╪¼ ┘ä┘Ç ╪º┘ä╪╖╪º╪¿┘é ╪º┘ä╪½╪º┘å┘è'));
  });

  test('┘â┘ä ╪º┘ä╪╖┘ê╪º╪¿┘é ╪¿╪º┘ä┘à╪╡╪╣╪» ╪¿╪«╪╖┘ê╪⌐ ┘ê╪¡╪»╪⌐', () {
    final r = findRoute(map, 'f0_ent2', id('┘à┘â╪¬╪¿ ╪º┘ä╪╣┘à┘è╪»'))!;
    expect(r.distance, closeTo(93.0, 1e-6));
    expect(r.floors, [0, 1, 2, 3]);
    final ups = r.steps().where((s) => s.kind == StepKind.up).toList();
    expect(ups.single.text, '╪«╪░ ╪º┘ä┘à╪╡╪╣╪» ┘ä┘Ç ╪º┘ä╪╖╪º╪¿┘é ╪º┘ä╪▒╪º╪¿╪╣');
    expect(r.steps().last.text, '┘ê╪╡┘ä╪¬: ┘à┘â╪¬╪¿ ╪º┘ä╪╣┘à┘è╪»');
  });

  test('╪º┘ä┘å╪▓┘ê┘ä', () {
    final r = findRoute(map, id('┘à┘â╪¬╪¿ 1'), 'f0_ent3')!;
    expect(r.distance, closeTo(112.5, 1e-6));
    expect(r.steps().where((s) => s.kind == StepKind.down).length, 1);
  });

  test('╪¿╪»┘ê┘å ╪»╪▒╪¼: ╪¿┘è╪▒┘ê╪¡ ╪¿╪º┘ä┘à╪╡╪╣╪»', () {
    final r = findRoute(map, 'f0_ent1', id('┘é╪º╪╣┘ç 203'), avoidStairs: true)!;
    expect(r.distance, closeTo(131.3, 1e-6));
    expect(r.nodes.where((n) => n.type == 'stairs'), isEmpty);
  });

  test('╪º┘ä╪¿╪»╪º┘è╪⌐ ┘å┘ü╪│ ╪º┘ä┘ê╪¼┘ç╪⌐', () {
    final r = findRoute(map, 'f0_ent1', 'f0_ent1')!;
    expect(r.nodes.length, 1);
    expect(r.distance, 0);
  });

  test('╪╣┘é╪»╪⌐ ┘à╪┤ ┘à┘ê╪¼┘ê╪»╪⌐', () {
    expect(findRoute(map, 'f0_ent1', 'xxx'), isNull);
  });

  test('A* ╪¿┘è╪╖┘ä╪╣ ┘å┘ü╪│ ╪ú┘é╪╡╪▒ ┘à╪│╪º┘ü╪⌐ ╪▓┘è Dijkstra ┘ä┘â┘ä ╪º┘ä╪ú╪▓┘ê╪º╪¼', () {
    final ids = map.destinations.map((n) => n.id).toList();
    for (final a in ids) {
      for (final b in ids) {
        final r = findRoute(map, a, b);
        expect(r?.distance, closeTo(dijkstra(map, a, b)!, 1e-6),
            reason: '$a ΓåÆ $b');
      }
    }
  });

  test('╪▒╪¿╪╖ ╪º┘ä╪ú╪│┘à╪º╪í ┘à┘å ╪┤╪º╪┤╪⌐ ╪º┘ä┘â┘ä┘è╪⌐', () {
    expect(map.findByName('it-smart 101')?.name, '┘é╪º╪╣┘ç 101');
    expect(map.findByName('┘é╪º╪╣╪⌐ 203')?.name, '┘é╪º╪╣┘ç 203');
    expect(map.findByName('it-lab 04')?.name, '┘à╪«╪¬╪¿╪▒ 4');
    expect(map.findByName('┘à┘â╪¬╪¿ ╪º┘ä╪╣┘à┘è╪»')?.floor, 3);
  });

  test('╪º┘ä╪¿╪¡╪½', () {
    expect(map.search('203').map((n) => n.name), ['┘é╪º╪╣┘ç 203']);
    expect(map.search('┘à╪»╪«┘ä').length, 4);
  });
}
