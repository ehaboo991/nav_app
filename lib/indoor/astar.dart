import 'dart:math' as math;

import 'indoor_models.dart';

/// ╪│╪▒╪╣╪⌐ ╪º┘ä┘à╪┤┘è ╪º┘ä┘ä┘è ╪¿┘å╪¡╪│╪¿ ┘ü┘è┘ç╪º ╪º┘ä┘ê┘é╪¬ (┘à╪¬╪▒/╪½╪º┘å┘è╪⌐)
const double kWalkingSpeed = 1.2;

enum StepKind { start, walk, turnLeft, turnRight, up, down, arrive }

class RouteStep {
  final StepKind kind;
  final String text;

  /// ╪º┘ä╪╖╪º╪¿┘é ╪º┘ä┘ä┘è ╪¿╪¬╪╡┘è╪▒ ┘ü┘è┘ç ╪º┘ä╪«╪╖┘ê╪⌐ (╪╣╪┤╪º┘å ┘å┘ü╪¬╪¡┘ç ┘ä┘à╪º ╪º┘ä┘à╪│╪¬╪«╪»┘à ┘è╪╢╪║╪╖ ╪╣┘ä┘è┘ç╪º)
  final int floor;

  const RouteStep(this.kind, this.text, this.floor);

  @override
  String toString() => text;
}

class IndoorRoute {
  final IndoorMap map;
  final List<IndoorNode> nodes;

  /// ┘à╪¼┘à┘ê╪╣ ╪¬┘â┘ä┘ü╪⌐ ╪º┘ä╪¡┘ê╪º┘ü (╪º┘ä┘à╪¬╪▒ + ╪¬┘â┘ä┘ü╪⌐ ╪º┘ä╪»╪▒╪¼)
  final double distance;

  IndoorRoute(this.map, this.nodes, this.distance);

  IndoorNode get start => nodes.first;
  IndoorNode get goal => nodes.last;

  Duration get eta => Duration(seconds: (distance / kWalkingSpeed).round());

  /// ╪º┘ä╪╖┘ê╪º╪¿┘é ╪º┘ä┘ä┘è ╪¿┘è┘à╪▒ ┘ü┘è┘ç╪º ╪º┘ä┘à╪│╪º╪▒ ╪¿╪º┘ä╪¬╪▒╪¬┘è╪¿
  List<int> get floors {
    final out = <int>[];
    for (final n in nodes) {
      if (out.isEmpty || out.last != n.floor) out.add(n.floor);
    }
    return out;
  }

  /// ╪ú╪¼╪▓╪º╪í ╪º┘ä┘à╪│╪º╪▒ ╪╣┘ä┘ë ╪╖╪º╪¿┘é ┘à╪╣┘è┘æ┘å (┘â┘ä ╪¼╪▓╪í = ┘å┘é╪º╪╖ ┘à╪¬╪¬╪º┘ä┘è╪⌐ ╪╣┘ä┘ë ┘å┘ü╪│ ╪º┘ä╪╖╪º╪¿┘é)
  List<List<IndoorNode>> segmentsOn(int level) {
    final out = <List<IndoorNode>>[];
    List<IndoorNode>? cur;
    for (final n in nodes) {
      if (n.floor == level) {
        (cur ??= <IndoorNode>[]).add(n);
      } else if (cur != null) {
        out.add(cur);
        cur = null;
      }
    }
    if (cur != null) out.add(cur);
    return out;
  }

  /// ╪¬╪╣┘ä┘è┘à╪º╪¬ ┘å╪╡┘è╪⌐ ╪«╪╖┘ê╪⌐ ╪¿╪«╪╖┘ê╪⌐
  List<RouteStep> steps({double turnDegrees = 40}) {
    final out = <RouteStep>[
      RouteStep(StepKind.start,
          '╪º╪¿╪»╪ú ┘à┘å ${start.name} (${map.floor(start.floor).name})', start.floor),
    ];
    double walked = 0;

    void flushWalk(int floor) {
      if (walked >= 1) {
        out.add(RouteStep(StepKind.walk, '╪º┘à╪┤┘É ${walked.round()} ┘à', floor));
      }
      walked = 0;
    }

    for (int i = 1; i < nodes.length; i++) {
      final a = nodes[i - 1], b = nodes[i];

      if (a.floor != b.floor) {
        flushWalk(a.floor);
        final up = b.floor > a.floor;
        final byElevator = a.type == 'elevator';
        // ┘å╪¼┘à╪╣ ┘â┘à ╪╖╪º╪¿┘é ┘ê╪▒╪º ╪¿╪╣╪╢ ╪¿┘å┘ü╪│ ╪º┘ä╪º╪¬╪¼╪º┘ç ╪¿╪«╪╖┘ê╪⌐ ┘ê╪¡╪»╪⌐
        int j = i;
        while (j + 1 < nodes.length &&
            nodes[j + 1].floor != nodes[j].floor &&
            (nodes[j + 1].floor > nodes[j].floor) == up) {
          j++;
        }
        final target = map.floor(nodes[j].floor).name;
        out.add(RouteStep(
          up ? StepKind.up : StepKind.down,
          byElevator
              ? '╪«╪░ ╪º┘ä┘à╪╡╪╣╪» ┘ä┘Ç $target'
              : (up ? '╪º╪╖┘ä╪╣ ╪╣┘ä┘ë ╪º┘ä╪»╪▒╪¼ ┘ä┘Ç $target' : '╪º┘å╪▓┘ä ╪╣┘ä┘ë ╪º┘ä╪»╪▒╪¼ ┘ä┘Ç $target'),
          nodes[j].floor,
        ));
        i = j;
        continue;
      }

      walked += _edgeCost(a, b);

      // ╪º┘å╪╣╪╖╪º┘ü╪ƒ (╪¿╪│ ╪Ñ╪░╪º ┘ü┘è ┘å┘é╪╖╪⌐ ╪¿╪╣╪»┘ç╪º ╪╣┘ä┘ë ┘å┘ü╪│ ╪º┘ä╪╖╪º╪¿┘é)
      if (i + 1 < nodes.length && nodes[i + 1].floor == b.floor) {
        final turn = _turn(a, b, nodes[i + 1], turnDegrees);
        if (turn != null) {
          flushWalk(b.floor);
          out.add(RouteStep(
            turn,
            turn == StepKind.turnRight ? '╪º┘å╪╣╪╖┘ü ┘è┘à┘è┘å╪º┘ï' : '╪º┘å╪╣╪╖┘ü ┘è╪│╪º╪▒╪º┘ï',
            b.floor,
          ));
        }
      }
    }
    flushWalk(goal.floor);
    out.add(RouteStep(StepKind.arrive, '┘ê╪╡┘ä╪¬: ${goal.name}', goal.floor));
    return out;
  }

  double _edgeCost(IndoorNode a, IndoorNode b) =>
      a.edges.firstWhere((e) => e.to == b.id).distance;

  /// ┘è┘à┘è┘å ╪ú┘ê ┘è╪│╪º╪▒ ╪¡╪│╪¿ ╪º╪¬╪¼╪º┘ç ╪º┘ä┘à╪┤┘è (╪º┘ä╪╡┘ê╪▒╪⌐: y ┘ä╪¬╪¡╪¬)
  StepKind? _turn(IndoorNode a, IndoorNode b, IndoorNode c, double minDeg) {
    final f = map.floor(b.floor);
    final v1x = (b.x - a.x) * f.imageWidth, v1y = (b.y - a.y) * f.imageHeight;
    final v2x = (c.x - b.x) * f.imageWidth, v2y = (c.y - b.y) * f.imageHeight;
    final l1 = _len(v1x, v1y), l2 = _len(v2x, v2y);
    if (l1 == 0 || l2 == 0) return null;
    final cos = ((v1x * v2x + v1y * v2y) / (l1 * l2)).clamp(-1.0, 1.0);
    final minCos = math.cos(minDeg * math.pi / 180);
    if (cos > minCos) return null; // ╪¬┘é╪▒┘è╪¿╪º┘ï ╪»╪║╪▒┘è
    final cross = v1x * v2y - v1y * v2x;
    return cross > 0 ? StepKind.turnRight : StepKind.turnLeft;
  }

  static double _len(double x, double y) => math.sqrt(x * x + y * y);
}

/// ╪ú┘é╪╡╪▒ ┘à╪│╪º╪▒ ╪¿┘è┘å ┘å┘é╪╖╪¬┘è┘å ╪¿╪«┘ê╪º╪▒╪▓┘à┘è╪⌐ A*.
/// ╪¿╪¬╪▒╪¼╪╣ null ╪Ñ╪░╪º ┘à╪º ┘ü┘è ╪╖╪▒┘è┘é.
///
/// ╪º┘ä╪¬┘é╪»┘è╪▒ (heuristic): ╪╣┘ä┘ë ┘å┘ü╪│ ╪º┘ä╪╖╪º╪¿┘é ╪º┘ä┘à╪│╪º┘ü╪⌐ ╪º┘ä┘à╪│╪¬┘é┘è┘à╪⌐ ├ù 0.9╪î
/// ┘ê╪╣┘ä┘ë ╪╖┘ê╪º╪¿┘é ┘à╪«╪¬┘ä┘ü╪⌐ ╪╣╪»╪» ╪º┘ä╪╖┘ê╪º╪¿┘é ├ù ╪ú┘é┘ä ╪¬┘â┘ä┘ü╪⌐ ╪»╪▒╪¼.
/// ╪º┘ä╪º╪½┘å┘è┘å ╪ú┘é┘ä ┘à┘å ╪º┘ä╪¬┘â┘ä┘ü╪⌐ ╪º┘ä╪¡┘é┘è┘é┘è╪⌐╪î ┘ü╪º┘ä┘à╪│╪º╪▒ ╪»╪º┘è┘à╪º┘ï ╪º┘ä╪ú┘é╪╡╪▒.
IndoorRoute? findRoute(
  IndoorMap map,
  String startId,
  String goalId, {
  bool avoidStairs = false,
}) {
  final start = map.nodes[startId];
  final goal = map.nodes[goalId];
  if (start == null || goal == null) return null;
  if (startId == goalId) return IndoorRoute(map, [start], 0);

  double h(IndoorNode n) {
    final floors = (n.floor - goal.floor).abs();
    if (floors == 0) return 0.9 * map.planarMeters(n, goal);
    return floors * map.minFloorLinkCost;
  }

  final g = <String, double>{startId: 0};
  final cameFrom = <String, String>{};
  final closed = <String>{};
  final open = _MinHeap()..push(startId, h(start));

  while (open.isNotEmpty) {
    final id = open.pop();
    if (!closed.add(id)) continue; // ┘à┘â╪▒╪▒ ╪¿╪º┘ä╪╖╪º╪¿┘ê╪▒
    if (id == goalId) break;

    final node = map.nodes[id]!;
    for (final e in node.edges) {
      final next = map.nodes[e.to];
      if (next == null || closed.contains(next.id)) continue;
      if (avoidStairs &&
          node.type == 'stairs' &&
          next.type == 'stairs' &&
          node.floor != next.floor) {
        continue;
      }
      final cost = g[id]! + e.distance;
      if (cost < (g[next.id] ?? double.infinity)) {
        g[next.id] = cost;
        cameFrom[next.id] = id;
        open.push(next.id, cost + h(next));
      }
    }
  }

  if (!g.containsKey(goalId)) return null;

  final path = <IndoorNode>[goal];
  var cur = goalId;
  while (cur != startId) {
    cur = cameFrom[cur]!;
    path.add(map.nodes[cur]!);
  }
  return IndoorRoute(map, path.reversed.toList(), g[goalId]!);
}

/// ╪╖╪º╪¿┘ê╪▒ ╪ú┘ê┘ä┘ê┘è╪⌐ ╪¿╪│┘è╪╖ (binary heap) ╪╣╪┤╪º┘å ┘à╪º ┘å╪╢┘è┘ü package
class _MinHeap {
  final List<String> _ids = [];
  final List<double> _keys = [];

  bool get isNotEmpty => _ids.isNotEmpty;

  void push(String id, double key) {
    _ids.add(id);
    _keys.add(key);
    int i = _ids.length - 1;
    while (i > 0) {
      final p = (i - 1) >> 1;
      if (_keys[p] <= _keys[i]) break;
      _swap(i, p);
      i = p;
    }
  }

  String pop() {
    final top = _ids.first;
    final lastId = _ids.removeLast();
    final lastKey = _keys.removeLast();
    if (_ids.isNotEmpty) {
      _ids[0] = lastId;
      _keys[0] = lastKey;
      int i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        int m = i;
        if (l < _ids.length && _keys[l] < _keys[m]) m = l;
        if (r < _ids.length && _keys[r] < _keys[m]) m = r;
        if (m == i) break;
        _swap(i, m);
        i = m;
      }
    }
    return top;
  }

  void _swap(int a, int b) {
    final ti = _ids[a];
    _ids[a] = _ids[b];
    _ids[b] = ti;
    final tk = _keys[a];
    _keys[a] = _keys[b];
    _keys[b] = tk;
  }
}
