/*import 'package:flutter_test/flutter_test.dart';
import 'package:mutah_nav/services/astar.dart';

double zeroH(String a, String b) => 0;

Graph build(List<List<dynamic>> edges) {
  final g = <String, Map<String, double>>{};
  for (final e in edges) {
    g.putIfAbsent(e[0], () => {})[e[1]] = (e[2] as num).toDouble();
    g.putIfAbsent(e[1], () => {})[e[0]] = (e[2] as num).toDouble();
  }
  return g;
}


void main() {
  final graph = build([['A','B',1], ['B','C',1], ['A','C',5]])
    ..putIfAbsent('D', () => {});

  test('WB-01 start equals goal', () {
    expect(aStar(graph, 'A', 'A', zeroH), ['A']);
  });

  test('WB-02 direct neighbor', () {
    expect(aStar(graph, 'A', 'B', zeroH), ['A', 'B']);
  });

  test('WB-03 shortest of several routes', () {
    expect(aStar(graph, 'A', 'C', zeroH), ['A', 'B', 'C']);
  });

  test('WB-04 longer route rejected', () {
    final g = build([['A','B',1], ['B','C',1], ['A','C',1]]);
    expect(aStar(g, 'A', 'C', zeroH), ['A', 'C']);
  });

  test('WB-05 unreachable goal', () {
    expect(aStar(graph, 'A', 'D', zeroH), isEmpty);
  });

  test('WB-06 multi-node reconstruction', () {
    final chain = build([['A','B',1], ['B','C',1], ['C','D',1], ['D','E',1]]);
    expect(aStar(chain, 'A', 'E', zeroH), ['A', 'B', 'C', 'D', 'E']);
  });
}*/
