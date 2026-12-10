import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'astar.dart';
import 'indoor_models.dart';

const Color _cyberTeal = Color(0xFF03303B);
const Color _aquaFoam = Color(0xFF96FCDF);
const Color _routeBlue = Color(0xFF1A73E8);
const Color _startGreen = Color(0xFF1E9E5A);
const Color _goalRed = Color(0xFFE5484D);

/// ┘à┘ä┘ü ╪«╪▒┘è╪╖╪⌐ ┘â┘ä┘è╪⌐ IT (┘ä╪º╪▓┘à ┘è┘â┘ê┘å ┘à╪╢╪º┘ü ╪¿┘Ç pubspec.yaml ╪¬╪¡╪¬ assets)
const String kItMapAsset = 'assets/maps/it_college.json';

Future<IndoorMap>? _itMapCache;

/// ╪¿╪¬╪¡┘à┘æ┘ä ╪º┘ä╪«╪▒┘è╪╖╪⌐ ┘à╪▒╪⌐ ┘ê╪¡╪»╪⌐ ┘ê╪¿╪¬╪«╪▓┘å┘ç╪º
Future<IndoorMap> loadItMap() => _itMapCache ??=
    rootBundle.loadString(kItMapAsset).then(IndoorMap.fromJsonString);

IconData iconForNode(IndoorNode n) {
  switch (n.type) {
    case 'room':
      return Icons.meeting_room_rounded;
    case 'lab':
      return Icons.computer_rounded;
    case 'office':
      return Icons.badge_rounded;
    case 'entrance':
      return Icons.door_front_door_rounded;
    case 'stairs':
      return Icons.stairs_rounded;
    case 'elevator':
      return Icons.elevator_rounded;
    default:
      return Icons.place_rounded;
  }
}

IconData _iconForStep(StepKind k) {
  switch (k) {
    case StepKind.start:
      return Icons.trip_origin_rounded;
    case StepKind.walk:
      return Icons.directions_walk_rounded;
    case StepKind.turnLeft:
      return Icons.turn_left_rounded;
    case StepKind.turnRight:
      return Icons.turn_right_rounded;
    case StepKind.up:
      return Icons.north_rounded;
    case StepKind.down:
      return Icons.south_rounded;
    case StepKind.arrive:
      return Icons.flag_rounded;
  }
}

/// ╪┤╪º╪┤╪⌐ ╪º┘ä┘à┘ä╪º╪¡╪⌐ ╪»╪º╪«┘ä ┘â┘ä┘è╪⌐ IT
class IndoorMapScreen extends StatefulWidget {
  /// ╪º╪│┘à ╪º┘ä┘ê╪¼┘ç╪⌐ ┘à┘å ╪¿╪º┘é┘è ╪º┘ä╪¬╪╖╪¿┘è┘é (┘à╪½┘ä╪º┘ï "it-smart 203")
  final String? destinationName;

  /// ╪ú┘ê id ╪º┘ä╪╣┘é╪»╪⌐ ┘à╪¿╪º╪┤╪▒╪⌐ ┘à┘å ╪º┘ä┘Ç JSON (┘à╪½┘ä╪º┘ï "n3")
  final String? destinationId;

  /// ┘å┘é╪╖╪⌐ ╪º┘ä╪¿╪»╪º┘è╪⌐╪¢ ╪Ñ╪░╪º null ╪¿┘å╪¿┘ä╪┤ ┘à┘å ╪ú┘ê┘ä ┘à╪»╪«┘ä
  final String? startId;

  const IndoorMapScreen({
    super.key,
    this.destinationName,
    this.destinationId,
    this.startId,
  });

  @override
  State<IndoorMapScreen> createState() => _IndoorMapScreenState();
}

class _IndoorMapScreenState extends State<IndoorMapScreen>
    with SingleTickerProviderStateMixin {
  IndoorMap? _map;
  Object? _error;

  IndoorNode? _start;
  IndoorNode? _goal;
  IndoorRoute? _route;
  int _floor = 0;

  final TransformationController _viewer = TransformationController();
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? const Color(0xFF01181E) : const Color(0xFFF2FFFB);
  Color get _surface => _isDark ? const Color(0xFF042A33) : Colors.white;
  Color get _title => _isDark ? _aquaFoam : _cyberTeal;
  Color get _sub =>
      _isDark ? _aquaFoam.withAlpha(170) : const Color(0xFF2A7F85);
  Color get _border =>
      _isDark ? _aquaFoam.withAlpha(45) : _aquaFoam.withAlpha(150);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _viewer.dispose();
    _draw.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final map = await loadItMap();
      if (!mounted) return;

      IndoorNode? goal;
      if (widget.destinationId != null) {
        goal = map.nodes[widget.destinationId];
      } else if (widget.destinationName != null) {
        goal = map.findByName(widget.destinationName!);
      }

      final start = (widget.startId != null ? map.nodes[widget.startId] : null) ??
          map.destinations.firstWhere(
            (n) => n.type == 'entrance',
            orElse: () => map.destinations.first,
          );

      setState(() {
        _map = map;
        _start = start;
        _goal = goal;
        _floor = start.floor;
      });
      _recompute();

      if (widget.destinationName != null && goal == null) {
        _toast('"${widget.destinationName}" ┘à╪┤ ┘à┘ê╪¼┘ê╪»╪⌐ ╪╣┘ä┘ë ╪º┘ä╪«╪▒┘è╪╖╪⌐ ┘ä╪│╪º╪î ╪º╪«╪¬╪º╪▒ ╪º┘ä┘ê╪¼┘ç╪⌐ ┘è╪»┘ê┘è╪º┘ï');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _recompute() {
    final map = _map;
    if (map == null || _start == null || _goal == null) {
      setState(() => _route = null);
      return;
    }
    final route = findRoute(map, _start!.id, _goal!.id);
    setState(() {
      _route = route;
      _floor = _start!.floor;
      _viewer.value = Matrix4.identity();
    });
    if (route == null) {
      _toast('┘à╪º ┘ü┘è ╪╖╪▒┘è┘é ╪¿┘è┘å ╪º┘ä┘å┘é╪╖╪¬┘è┘å');
    } else {
      _draw.forward(from: 0);
    }
  }

  void _setFloor(int level) {
    if (level == _floor) return;
    setState(() {
      _floor = level;
      _viewer.value = Matrix4.identity();
    });
    if (_route != null) _draw.forward(from: 0);
  }

  void _toast(String msg) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    });
  }

  // ====================== ╪º╪«╪¬┘è╪º╪▒ ╪º┘ä┘å┘é╪º╪╖ ======================
  Future<void> _pick({required bool isStart}) async {
    final map = _map;
    if (map == null) return;
    final picked = await showModalBottomSheet<IndoorNode>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: _NodePickerSheet(
          map: map,
          title: isStart ? '┘à┘å ┘ê┘è┘å ╪¿╪¬╪¿┘ä╪┤╪ƒ' : '┘ê┘è┘å ╪▒╪º┘è╪¡╪ƒ',
          titleColor: _title,
          subColor: _sub,
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _goal = picked;
      }
    });
    _recompute();
  }

  void _swap() {
    setState(() {
      final t = _start;
      _start = _goal;
      _goal = t;
    });
    _recompute();
  }

  /// ╪╢╪║╪╖╪⌐ ╪╣┘ä┘ë ╪º┘ä╪«╪▒┘è╪╖╪⌐: ╪Ñ╪░╪º ┘é╪▒┘è╪¿╪⌐ ┘à┘å ┘é╪º╪╣╪⌐ ╪¿┘å╪╣╪▒╪╢ ╪«┘è╪º╪▒╪º╪¬
  void _onMapTap(Offset local, Size size) {
    final map = _map;
    if (map == null) return;
    IndoorNode? best;
    double bestD = double.infinity;
    for (final n in map.nodesOn(_floor)) {
      if (!n.isDestination) continue;
      final d = (Offset(n.x * size.width, n.y * size.height) - local).distance;
      if (d < bestD) {
        bestD = d;
        best = n;
      }
    }
    // ╪º┘ä┘à╪│╪º┘ü╪⌐ ╪¿╪Ñ╪¡╪»╪º╪½┘è╪º╪¬ ╪º┘ä╪╡┘ê╪▒╪⌐ ┘é╪¿┘ä ╪º┘ä╪▓┘ê┘à╪¢ ┘å┘é╪│┘à┘ç╪º ╪╣┘ä┘ë ╪º┘ä╪▓┘ê┘à ╪╣╪┤╪º┘å ╪¬╪╢┘ä ┘à╪▒┘è╪¡╪⌐
    final scale = _viewer.value.getMaxScaleOnAxis();
    if (best == null || bestD > 28 / scale) return;
    final node = best;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(iconForNode(node), color: _title),
                title: Text(node.name,
                    style: TextStyle(
                        color: _title, fontWeight: FontWeight.w800)),
                subtitle: Text(map.floor(node.floor).name,
                    style: TextStyle(color: _sub)),
              ),
              ListTile(
                leading: const Icon(Icons.flag_rounded, color: _goalRed),
                title: Text('╪▒┘ê╪¡ ┘ä┘ç┘ê┘å', style: TextStyle(color: _title)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _goal = node);
                  _recompute();
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.trip_origin_rounded, color: _startGreen),
                title: Text('╪ú┘å╪º ┘ç┘ê┘å (╪º╪¿╪»╪ú ┘à┘å ┘ç┘ê┘å)',
                    style: TextStyle(color: _title)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _start = node);
                  _recompute();
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ====================== ╪º┘ä╪¿┘å╪º╪í ======================
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _cyberTeal,
          foregroundColor: _aquaFoam,
          title: const Text('╪º┘ä┘à┘ä╪º╪¡╪⌐ ╪»╪º╪«┘ä ╪º┘ä┘â┘ä┘è╪⌐',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '┘à╪º ┘é╪»╪▒┘å╪º ┘å╪¡┘à┘æ┘ä ╪º┘ä╪«╪▒┘è╪╖╪⌐:\n$_error\n\n'
            '╪¬╪ú┘â╪» ╪Ñ┘å┘ç $kItMapAsset ┘à╪╢╪º┘ü ╪¿┘Ç pubspec.yaml',
            textAlign: TextAlign.center,
            style: TextStyle(color: _title),
          ),
        ),
      );
    }
    final map = _map;
    if (map == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        _pickers(),
        _floorTabs(map),
        Expanded(child: _mapView(map)),
        if (_route != null) _summary(map, _route!),
      ],
    );
  }

  Widget _pickers() {
    Widget field(String label, IndoorNode? n, Color dot, VoidCallback onTap) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Row(
            children: [
              Icon(Icons.circle, size: 12, color: dot),
              const SizedBox(width: 10),
              Text('$label  ',
                  style: TextStyle(color: _sub, fontSize: 13)),
              Expanded(
                child: Text(
                  n?.name ?? '╪º╪«╪¬╪º╪▒ΓÇª',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _title,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                field('┘à┘å', _start, _startGreen, () => _pick(isStart: true)),
                Divider(height: 1, color: _border),
                field('╪Ñ┘ä┘ë', _goal, _goalRed, () => _pick(isStart: false)),
              ],
            ),
          ),
          IconButton(
            tooltip: '╪¿╪»┘æ┘ä',
            onPressed: _swap,
            icon: Icon(Icons.swap_vert_rounded, color: _title),
          ),
        ],
      ),
    );
  }

  Widget _floorTabs(IndoorMap map) {
    final onRoute = _route?.floors.toSet() ?? const <int>{};
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final f in map.floors)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                showCheckmark: false,
                selected: f.level == _floor,
                onSelected: (_) => _setFloor(f.level),
                selectedColor: _isDark ? _aquaFoam : _cyberTeal,
                backgroundColor: _surface,
                side: BorderSide(color: _border),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      f.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: f.level == _floor
                            ? (_isDark ? _cyberTeal : _aquaFoam)
                            : _title,
                      ),
                    ),
                    if (onRoute.contains(f.level)) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.circle, size: 8, color: _routeBlue),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mapView(IndoorMap map) {
    final floor = map.floor(_floor);
    return ClipRect(
      child: InteractiveViewer(
        transformationController: _viewer,
        minScale: 1,
        maxScale: 6,
        boundaryMargin: const EdgeInsets.all(60),
        child: Center(
          child: AspectRatio(
            aspectRatio: floor.aspectRatio,
            child: LayoutBuilder(
              builder: (context, c) {
                final size = c.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _onMapTap(d.localPosition, size),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _floorImage(floor),
                      AnimatedBuilder(
                        animation: _draw,
                        builder: (_, __) => CustomPaint(
                          painter: _IndoorPainter(
                            map: map,
                            floor: _floor,
                            route: _route,
                            start: _start,
                            goal: _goal,
                            progress: Curves.easeInOut.transform(_draw.value),
                            dotColor: _isDark ? _aquaFoam : _cyberTeal,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _floorImage(IndoorFloor floor) {
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            '╪╡┘ê╪▒╪⌐ ╪º┘ä┘à╪«╪╖╪╖ ┘à╪┤ ┘à┘ê╪¼┘ê╪»╪⌐\n${floor.image ?? ''}',
            textAlign: TextAlign.center,
            style: TextStyle(color: _sub, fontSize: 12),
          ),
        ),
      ),
    );
    if (floor.image == null) return placeholder;
    return Image.asset(
      floor.image!,
      fit: BoxFit.fill, // AspectRatio ╪ú╪╡┘ä╪º┘ï ┘å┘ü╪│ ┘å╪│╪¿╪⌐ ╪º┘ä╪╡┘ê╪▒╪⌐
      errorBuilder: (_, __, ___) => placeholder,
    );
  }

  Widget _summary(IndoorMap map, IndoorRoute route) {
    final minutes = (route.eta.inSeconds / 60).ceil().clamp(1, 999);
    final floors = route.floors;
    final idx = floors.indexOf(_floor);
    final nextFloor =
        (idx >= 0 && idx + 1 < floors.length) ? floors[idx + 1] : null;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          18, 14, 18, 14 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 14),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_walk_rounded, color: _routeBlue),
              const SizedBox(width: 6),
              Text(
                '$minutes ╪»  ΓÇó  ${route.distance.round()} ┘à ╪¬┘é╪▒┘è╪¿╪º┘ï',
                style: TextStyle(
                  color: _title,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _showSteps(route),
                icon: const Icon(Icons.list_rounded),
                label: const Text('╪º┘ä╪«╪╖┘ê╪º╪¬'),
              ),
            ],
          ),
          if (floors.length > 1) ...[
            const SizedBox(height: 4),
            Text(
              floors.map((f) => map.floor(f).name).join('  ΓåÉ  '),
              style: TextStyle(color: _sub, fontSize: 12.5),
            ),
          ],
          if (nextFloor != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _cyberTeal,
                  foregroundColor: _aquaFoam,
                ),
                onPressed: () => _setFloor(nextFloor),
                icon: Icon(nextFloor > _floor
                    ? Icons.north_rounded
                    : Icons.south_rounded),
                label: Text('┘â┘à┘æ┘ä ╪╣┘ä┘ë ${map.floor(nextFloor).name}'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showSteps(IndoorRoute route) {
    final steps = route.steps();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.9,
          builder: (_, scroll) => ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: steps.length,
            itemBuilder: (_, i) {
              final s = steps[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: _routeBlue.withAlpha(30),
                  child: Icon(_iconForStep(s.kind), color: _routeBlue),
                ),
                title: Text(s.text, style: TextStyle(color: _title)),
                onTap: () {
                  Navigator.pop(ctx);
                  _setFloor(s.floor);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

// ====================== ╪º┘ä╪▒╪│┘à ┘ü┘ê┘é ╪º┘ä┘à╪«╪╖╪╖ ======================
class _IndoorPainter extends CustomPainter {
  final IndoorMap map;
  final int floor;
  final IndoorRoute? route;
  final IndoorNode? start;
  final IndoorNode? goal;
  final double progress;
  final Color dotColor;

  _IndoorPainter({
    required this.map,
    required this.floor,
    required this.route,
    required this.start,
    required this.goal,
    required this.progress,
    required this.dotColor,
  });

  Offset _p(IndoorNode n, Size s) => Offset(n.x * s.width, n.y * s.height);

  @override
  void paint(Canvas canvas, Size size) {
    // ┘å┘é╪º╪╖ ╪º┘ä┘é╪º╪╣╪º╪¬ (╪╣╪┤╪º┘å ╪º┘ä┘à╪│╪¬╪«╪»┘à ┘è╪╣╪▒┘ü ┘ê┘è┘å ┘è╪╢╪║╪╖)
    final dot = Paint()..color = dotColor.withAlpha(110);
    for (final n in map.nodesOn(floor)) {
      if (n.isDestination) canvas.drawCircle(_p(n, size), 4, dot);
    }

    final r = route;
    if (r != null) {
      final segments = r.segmentsOn(floor);

      // ╪º┘ä┘à╪│╪º╪▒╪î ╪¿┘è╪¬╪▒╪│┘à ╪¬╪»╪▒┘è╪¼┘è╪º┘ï ╪¡╪│╪¿ progress
      final path = Path();
      for (final seg in segments) {
        path.moveTo(_p(seg.first, size).dx, _p(seg.first, size).dy);
        for (final n in seg.skip(1)) {
          final o = _p(n, size);
          path.lineTo(o.dx, o.dy);
        }
      }
      final drawn = _partial(path, progress);
      canvas.drawPath(
        drawn,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        drawn,
        Paint()
          ..color = _routeBlue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // ╪ú┘à╪º┘â┘å ╪¬╪║┘è┘è╪▒ ╪º┘ä╪╖╪º╪¿┘é ╪╣┘ä┘ë ┘ç╪º┘ä╪╖╪º╪¿┘é
      for (int i = 0; i + 1 < r.nodes.length; i++) {
        final a = r.nodes[i], b = r.nodes[i + 1];
        if (a.floor == b.floor) continue;
        if (a.floor == floor) {
          _badge(canvas, _p(a, size),
              b.floor > a.floor ? Icons.north_rounded : Icons.south_rounded);
        } else if (b.floor == floor && (i + 2 >= r.nodes.length ||
            r.nodes[i + 2].floor == floor)) {
          _badge(canvas, _p(b, size), Icons.stairs_rounded);
        }
      }
    }

    if (start?.floor == floor) _marker(canvas, _p(start!, size), _startGreen);
    if (goal?.floor == floor) _marker(canvas, _p(goal!, size), _goalRed);
  }

  Path _partial(Path full, double t) {
    if (t >= 1) return full;
    final metrics = full.computeMetrics().toList();
    final total = metrics.fold<double>(0, (s, m) => s + m.length);
    var left = total * t;
    final out = Path();
    for (final m in metrics) {
      if (left <= 0) break;
      out.addPath(
          m.extractPath(0, left < m.length ? left : m.length), Offset.zero);
      left -= m.length;
    }
    return out;
  }

  void _marker(Canvas c, Offset o, Color color) {
    c.drawCircle(o, 10, Paint()..color = Colors.white);
    c.drawCircle(o, 7, Paint()..color = color);
  }

  void _badge(Canvas c, Offset o, IconData icon) {
    c.drawCircle(o, 13, Paint()..color = _routeBlue);
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 16,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_IndoorPainter old) =>
      old.progress != progress ||
      old.floor != floor ||
      old.route != route ||
      old.start != start ||
      old.goal != goal ||
      old.dotColor != dotColor;
}

// ====================== ┘é╪º╪ª┘à╪⌐ ╪º╪«╪¬┘è╪º╪▒ ┘à┘â╪º┘å ======================
class _NodePickerSheet extends StatefulWidget {
  final IndoorMap map;
  final String title;
  final Color titleColor;
  final Color subColor;

  const _NodePickerSheet({
    required this.map,
    required this.title,
    required this.titleColor,
    required this.subColor,
  });

  @override
  State<_NodePickerSheet> createState() => _NodePickerSheetState();
}

class _NodePickerSheetState extends State<_NodePickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final results = widget.map.search(_q);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 14),
            Text(widget.title,
                style: TextStyle(
                  color: widget.titleColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                )),
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: '╪»┘ê┘æ╪▒: 203 ╪î ┘à╪«╪¬╪¿╪▒ 4 ╪î ┘à┘â╪¬╪¿ ╪î ┘à╪»╪«┘äΓÇª',
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Text('┘à╪º ┘ü┘è ┘å╪¬╪º╪ª╪¼',
                          style: TextStyle(color: widget.subColor)))
                  : ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final n = results[i];
                        return ListTile(
                          leading:
                              Icon(iconForNode(n), color: widget.titleColor),
                          title: Text(n.name,
                              style: TextStyle(color: widget.titleColor)),
                          subtitle: Text(widget.map.floor(n.floor).name,
                              style: TextStyle(color: widget.subColor)),
                          onTap: () => Navigator.pop(context, n),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
