import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'astar.dart';
import 'indoor_models.dart';

/// بتميّز الأسماء المكررة على نفس الطابق حسب مكانها
String displayName(IndoorMap map, IndoorNode n) {
  final repeated = map.nodesOn(n.floor).where((o) => o.name == n.name).length > 1;
  if (!repeated) return n.name;
  final v = n.y < 0.4 ? 'فوق' : (n.y > 0.6 ? 'تحت' : 'بالنص');
  final h = n.x < 0.4 ? 'يسار' : (n.x > 0.6 ? 'يمين' : 'وسط');
  return '${n.name} ($v $h)';
}

/// أسماء الأماكن فوق الخريطة
class LabelsPainter extends CustomPainter {
  final IndoorMap map;
  final int floor;
  final double zoom;

  LabelsPainter(this.map, this.floor, this.zoom);

  @override
  void paint(Canvas canvas, Size size) {
    for (final n in map.nodesOn(floor)) {
      if (!n.isDestination || n.type == 'entrance') continue;
      if (n.type == 'office' && zoom < 2) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: n.name.split(' - ').first.replaceFirst('قاعه ', ''),
          style: TextStyle(
            color: const Color(0xFF03303B),
            fontSize: 10 / zoom,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas,
          Offset(n.x * size.width - tp.width / 2, n.y * size.height + 5 / zoom));
    }
  }

  @override
  bool shouldRepaint(LabelsPainter old) =>
      old.floor != floor || old.zoom != zoom;
}

/// مفتاح الألوان
class MapLegend extends StatelessWidget {
  final Color textColor;
  const MapLegend({super.key, required this.textColor});

  @override
  Widget build(BuildContext context) {
    const items = {
      'قاعة': Color(0xFFDCEBFF),
      'مختبر': Color(0xFFE5DEFF),
      'مكتب': Color(0xFFFFEFD2),
      'حمامات': Color(0xFFD5F3F1),
      'درج/مصعد': Color(0xFFFFE0D6),
    };
    return Wrap(
      spacing: 14,
      alignment: WrapAlignment.center,
      children: [
        for (final e in items.entries)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                  color: e.value, border: Border.all(color: Colors.blueGrey)),
            ),
            const SizedBox(width: 4),
            Text(e.key, style: TextStyle(color: textColor, fontSize: 14)),
          ]),
      ],
    );
  }
}

/// تكبير تلقائي على جزء المسار بالطابق الحالي
Matrix4 fitRoute(Size view, double aspect, List<IndoorNode> nodes) {
  if (nodes.isEmpty) return Matrix4.identity();
  final w = math.min(view.width, view.height * aspect);
  final h = w / aspect;
  final xs = nodes.map((n) => (view.width - w) / 2 + n.x * w);
  final ys = nodes.map((n) => (view.height - h) / 2 + n.y * h);
  final left = xs.reduce(math.min), right = xs.reduce(math.max);
  final top = ys.reduce(math.min), bottom = ys.reduce(math.max);
  final s = math
      .min(view.width / (right - left + 80), view.height / (bottom - top + 80))
      .clamp(1.0, 2.5);
  final tx = (view.width / 2 - s * (left + right) / 2)
      .clamp(view.width * (1 - s), 0.0);
  final ty = (view.height / 2 - s * (top + bottom) / 2)
      .clamp(view.height * (1 - s), 0.0);
  return Matrix4(s, 0, 0, 0, 0, s, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1);
}

/// خطوات مختصرة: بتتجاهل الانعطافات الصغيرة وبتذكر معالم
List<RouteStep> friendlySteps(IndoorRoute route) {
  final map = route.map;
  final nodes = route.nodes;
  final out = <RouteStep>[
    RouteStep(
        StepKind.start,
        'ابدأ من ${displayName(map, route.start)} (${map.floor(route.start.floor).name})',
        route.start.floor),
  ];
  double walked = 0;
  Offset? heading;

  String near(IndoorNode at) {
    IndoorNode? best;
    var bestD = 12.0;
    for (final n in map.nodesOn(at.floor)) {
      if (!['room', 'lab', 'service'].contains(n.type) || n.id == route.goal.id) {
        continue;
      }
      final d = map.planarMeters(at, n);
      if (d < bestD) {
        best = n;
        bestD = d;
      }
    }
    return best == null ? '' : ' عند ${displayName(map, best)}';
  }

  void flush(int floor) {
    if (walked >= 2) {
      out.add(RouteStep(StepKind.walk, 'امشِ حوالي ${walked.round()} م', floor));
    }
    walked = 0;
    heading = null;
  }

  for (var i = 1; i < nodes.length; i++) {
    final a = nodes[i - 1], b = nodes[i];
    if (a.floor != b.floor) {
      flush(a.floor);
      var j = i;
      while (j + 1 < nodes.length && nodes[j + 1].floor != nodes[j].floor) {
        j++;
      }
      final up = nodes[j].floor > a.floor;
      final how = a.type == 'elevator'
          ? 'خذ المصعد'
          : (up ? 'اطلع على الدرج' : 'انزل على الدرج');
      out.add(RouteStep(up ? StepKind.up : StepKind.down,
          '$how لـ ${map.floor(nodes[j].floor).name}', nodes[j].floor));
      i = j;
      continue;
    }
    final len = map.planarMeters(a, b);
    final f = map.floor(a.floor);
    final dir =
        Offset((b.x - a.x) * f.imageWidth, (b.y - a.y) * f.imageHeight);
    if (len >= 4) {
      final h = heading;
      if (h != null) {
        final cos = (h.dx * dir.dx + h.dy * dir.dy) / (h.distance * dir.distance);
        if (cos < 0.76) {
          final right = h.dx * dir.dy - h.dy * dir.dx > 0;
          final landmark = near(a);
          flush(a.floor);
          out.add(RouteStep(
              right ? StepKind.turnRight : StepKind.turnLeft,
              'انعطف ${right ? 'يميناً' : 'يساراً'}$landmark',
              a.floor));
        }
      }
      heading = dir;
    }
    walked += len;
  }
  flush(route.goal.floor);
  out.add(RouteStep(StepKind.arrive,
      'وصلت: ${displayName(map, route.goal)}', route.goal.floor));
  return out;
}
