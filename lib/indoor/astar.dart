import 'dart:math' as math;

import 'indoor_models.dart';

/// سرعة المشي اللي بنحسب فيها الوقت (متر/ثانية)
const double kWalkingSpeed = 1.2;

enum StepKind { start, walk, turnLeft, turnRight, up, down, arrive }

class RouteStep {
  final StepKind kind;
  final String text;

  /// الطابق اللي بتصير فيه الخطوة (عشان نفتحه لما المستخدم يضغط عليها)
  final int floor;

  const RouteStep(this.kind, this.text, this.floor);

  @override
  String toString() => text;
}

class IndoorRoute {
  final IndoorMap map;
  final List<IndoorNode> nodes;

  /// مجموع تكلفة الحواف (المتر + تكلفة الدرج)
  final double distance;

  IndoorRoute(this.map, this.nodes, this.distance);

  IndoorNode get start => nodes.first;
  IndoorNode get goal => nodes.last;

  Duration get eta => Duration(seconds: (distance / kWalkingSpeed).round());

  /// الطوابق اللي بيمر فيها المسار بالترتيب
  List<int> get floors {
    final out = <int>[];
    for (final n in nodes) {
      if (out.isEmpty || out.last != n.floor) out.add(n.floor);
    }
    return out;
  }

  /// أجزاء المسار على طابق معيّن (كل جزء = نقاط متتالية على نفس الطابق)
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

  /// تعليمات نصية خطوة بخطوة
  List<RouteStep> steps({double turnDegrees = 40}) {
    final out = <RouteStep>[
      RouteStep(StepKind.start,
          'ابدأ من ${start.name} (${map.floor(start.floor).name})', start.floor),
    ];
    double walked = 0;

    void flushWalk(int floor) {
      if (walked >= 1) {
        out.add(RouteStep(StepKind.walk, 'امشِ ${walked.round()} م', floor));
      }
      walked = 0;
    }

    for (int i = 1; i < nodes.length; i++) {
      final a = nodes[i - 1], b = nodes[i];

      if (a.floor != b.floor) {
        flushWalk(a.floor);
        final up = b.floor > a.floor;
        final byElevator = a.type == 'elevator';
        // نجمع كم طابق ورا بعض بنفس الاتجاه بخطوة وحدة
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
              ? 'خذ المصعد لـ $target'
              : (up ? 'اطلع على الدرج لـ $target' : 'انزل على الدرج لـ $target'),
          nodes[j].floor,
        ));
        i = j;
        continue;
      }

      walked += _edgeCost(a, b);

      // انعطاف؟ (بس إذا في نقطة بعدها على نفس الطابق)
      if (i + 1 < nodes.length && nodes[i + 1].floor == b.floor) {
        final turn = _turn(a, b, nodes[i + 1], turnDegrees);
        if (turn != null) {
          flushWalk(b.floor);
          out.add(RouteStep(
            turn,
            turn == StepKind.turnRight ? 'انعطف يميناً' : 'انعطف يساراً',
            b.floor,
          ));
        }
      }
    }
    flushWalk(goal.floor);
    out.add(RouteStep(StepKind.arrive, 'وصلت: ${goal.name}', goal.floor));
    return out;
  }

  double _edgeCost(IndoorNode a, IndoorNode b) =>
      a.edges.firstWhere((e) => e.to == b.id).distance;

  /// يمين أو يسار حسب اتجاه المشي (الصورة: y لتحت)
  StepKind? _turn(IndoorNode a, IndoorNode b, IndoorNode c, double minDeg) {
    final f = map.floor(b.floor);
    final v1x = (b.x - a.x) * f.imageWidth, v1y = (b.y - a.y) * f.imageHeight;
    final v2x = (c.x - b.x) * f.imageWidth, v2y = (c.y - b.y) * f.imageHeight;
    final l1 = _len(v1x, v1y), l2 = _len(v2x, v2y);
    if (l1 == 0 || l2 == 0) return null;
    final cos = ((v1x * v2x + v1y * v2y) / (l1 * l2)).clamp(-1.0, 1.0);
    final minCos = math.cos(minDeg * math.pi / 180);
    if (cos > minCos) return null; // تقريباً دغري
    final cross = v1x * v2y - v1y * v2x;
    return cross > 0 ? StepKind.turnRight : StepKind.turnLeft;
  }

  static double _len(double x, double y) => math.sqrt(x * x + y * y);
}

/// أقصر مسار بين نقطتين بخوارزمية A*.
/// بترجع null إذا ما في طريق.
///
/// التقدير (heuristic): على نفس الطابق المسافة المستقيمة × 0.9،
/// وعلى طوابق مختلفة عدد الطوابق × أقل تكلفة درج.
/// الاثنين أقل من التكلفة الحقيقية، فالمسار دايماً الأقصر.
IndoorRoute? findRoute(
  IndoorMap map,
  String startId,
  String goalId, {
  bool avoidStairs = false,
  bool avoidElevator = false,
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
    if (!closed.add(id)) continue; // مكرر بالطابور
    if (id == goalId) break;

    final node = map.nodes[id]!;
    // القاعة اللي إلها بابين مش ممر: ما بنمرّ من جواها لمكان ثاني
    if (id != startId && node.isDestination && node.type != 'entrance') {
      continue;
    }
    for (final e in node.edges) {
      final next = map.nodes[e.to];
      if (next == null || closed.contains(next.id)) continue;
      if (avoidStairs &&
          node.type == 'stairs' &&
          next.type == 'stairs' &&
          node.floor != next.floor) {
        continue;
      }
      if (avoidElevator &&
          node.type == 'elevator' &&
          next.type == 'elevator') {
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

/// طابور أولوية بسيط (binary heap) عشان ما نضيف package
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
