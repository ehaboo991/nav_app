import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'astar.dart';
import 'indoor_extras.dart';
import 'indoor_models.dart';

class NavStep {
  final String text;
  final IconData icon;
  final int floor;

  /// النقاط اللي الكاميرا بتقرّب عليها بهالخطوة
  final List<IndoorNode> focus;

  const NavStep(this.text, this.icon, this.floor, this.focus);
}

/// زاوية الانعطاف من الاتجاه a→b للاتجاه c→d بالدرجات: موجب = يمين ، سالب = شمال
double _turn(IndoorMap map, IndoorNode a, IndoorNode b,
    IndoorNode c, IndoorNode d) {
  final f = map.floor(b.floor);
  final ux = (b.x - a.x) * f.imageWidth, uy = (b.y - a.y) * f.imageHeight;
  final vx = (d.x - c.x) * f.imageWidth, vy = (d.y - c.y) * f.imageHeight;
  return math.atan2(ux * vy - uy * vx, ux * vx + uy * vy) * 180 / math.pi;
}

/// أقرب مكان معروف لنقطة الانعطاف (لحد 12 متر)
String _near(IndoorMap map, IndoorNode at, Set<String> skip) {
  IndoorNode? best;
  var bestD = 12.0;
  for (final n in map.nodesOn(at.floor)) {
    if (!const ['room', 'lab', 'service'].contains(n.type) || skip.contains(n.id)) continue;
    final d = map.planarMeters(at, n);
    if (d < bestD) {
      best = n;
      bestD = d;
    }
  }
  return best == null ? '' : ' عند ${displayName(map, best)}';
}

List<NavStep> buildNavSteps(IndoorMap map, IndoorRoute route) {
  final p = route.nodes;
  if (p.length < 2) return const [];

  final skip = {p.first.id, p.last.id};
  final steps = <NavStep>[];
  var from = 0; // بداية المقطع الحالي
  var meters = 0.0;

  // آخر وصلة طويلة (4 م أو أكثر)، عشان نتجاهل التعرجات الصغيرة
  IndoorNode? hFrom, hTo;

  String walk() =>
      meters < 1 ? 'امشِ للأمام' : 'امشِ للأمام ${meters.round()} م';

  void add(String text, IconData icon, int to) {
    steps.add(NavStep(text, icon, p[to].floor, p.sublist(from, to + 1)));
    from = to;
    meters = 0;
  }

  for (var i = 1; i < p.length; i++) {
    final prev = p[i - 1], node = p[i];

    // تغيير طابق
    if (node.floor != prev.floor) {
      var j = i;
      while (j + 1 < p.length && p[j + 1].floor != p[j].floor) {
        j++;
      }
      final up = p[j].floor > prev.floor;
      final by = prev.type == 'elevator' ? 'بالمصعد' : 'بالدرج';
      steps.add(NavStep(
        '${up ? 'اصعد' : 'انزل'} $by إلى ${map.floor(p[j].floor).name}',
        up ? Icons.north_rounded : Icons.south_rounded,
        prev.floor,
        [p[i > 1 ? i - 2 : i - 1], prev],
      ));
      from = j;
      meters = 0;
      i = j;
      hFrom = hTo = null;
      continue;
    }

    final len = map.planarMeters(prev, node);
    meters += len;
    if (len >= 4) {
      hFrom = prev;
      hTo = node;
    }
    if (i == p.length - 1 || p[i + 1].floor != node.floor) {
      if (i < p.length - 1) {
        final link = p[i].type == 'elevator' ? 'المصعد' : 'الدرج';
        add('${walk()} حتى $link', Icons.directions_walk_rounded, i);
      }
      continue;
    }

    final angle = _turn(map, hFrom ?? prev, hTo ?? node, node, p[i + 1]);
    final right = angle > 0;
    // آخر وصلة: من الممر لباب الوجهة
    if (i == p.length - 2) {
      final side = angle.abs() < 30
          ? 'قدامك'
          : (right ? 'على يمينك' : 'على يسارك');
      add('${walk()}، وجهتك $side', Icons.directions_walk_rounded, i);
    } else if (hTo != null &&
        map.planarMeters(node, p[i + 1]) >= 4 &&
        angle.abs() > 40) {
      add(
        '${walk()}، ثم انعطف ${right ? 'يميناً' : 'يساراً'}${_near(map, node, skip)}',
        right ? Icons.turn_right_rounded : Icons.turn_left_rounded,
        i,
      );
    }
  }

  steps.add(NavStep(
    'وصلت: ${displayName(map, p.last)}',
    Icons.flag_rounded,
    p.last.floor,
    p.sublist(p.length - 2),
  ));
  return steps;
}

/// شاشة وضع الملاحة: تعليمة فوق، الخريطة بالنص، وأزرار تحت
class NavView extends StatelessWidget {
  final Widget map;
  final NavStep step;
  final int index;
  final int total;
  final String floorName;
  final ValueChanged<int> onGo;
  final VoidCallback onExit;

  const NavView({
    super.key,
    required this.map,
    required this.step,
    required this.index,
    required this.total,
    required this.floorName,
    required this.onGo,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final last = index == total - 1;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFF03303B),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(step.icon, size: 40, color: const Color(0xFF96FCDF)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    step.text,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('$floorName  •  خطوة ${index + 1} من $total'),
          ),
          Expanded(child: map),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton(
                    onPressed: onExit, icon: const Icon(Icons.close_rounded)),
                OutlinedButton(
                  onPressed: index == 0 ? null : () => onGo(index - 1),
                  child: const Text('السابق'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: last ? onExit : () => onGo(index + 1),
                    child: Text(last ? 'إنهاء' : 'التالي'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}