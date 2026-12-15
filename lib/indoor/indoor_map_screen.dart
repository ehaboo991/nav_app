import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../screens/app_pallete.dart';
import 'astar.dart';
import '../screens/home_page_screens.dart' show cyberTeal, aquaFoam;
import 'indoor_extras.dart';
import 'indoor_models.dart';
import 'turn_by_turn.dart';

const Color _routeBlue = Color(0xFF1A73E8);
const Color _startGreen = Color(0xFF1E9E5A);
const Color _goalRed = Color(0xFFE5484D);

const _sheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
);

/// ملف خريطة كلية IT (لازم يكون مضاف بـ pubspec.yaml تحت assets)
const String kItMapAsset = 'assets/maps/it_college.json';

/// ملف خريطة مجمع الكندي
const String kKindiMapAsset = 'assets/maps/kindi.json';

/// ملف خريطة كلية الهندسة
const String kEngineeringMapAsset = 'assets/maps/engineering.json';

/// id نقطة "موقعي" اللي بنضيفها مؤقتاً على الخريطة المخزنة
const String _myLocationId = 'my_location';

/// هل هالقاعة من كلية IT؟ ("it-smart 103" ، "it-lab 01").
/// لازم نفحصها قبل ما نفتح المخطط الداخلي، لأنه "203c" (طب الأسنان) رقمها
/// بيطابق قاعة 203 بالـ IT وبتطلع وجهة غلط.
bool isItCollegeRoom(String place) =>
    RegExp(r'^\s*it[\s\-_]', caseSensitive: false).hasMatch(place) ||
    place.contains('تكنولوجيا المعلومات');

/// "it-smart 108" / "IT 108" / "108" → "108"
String? _roomNumber(String s) =>
    RegExp(r'\d+[a-zA-Z]?').firstMatch(s)?.group(0)?.toLowerCase();

/// بيدوّر بالاسم أول، وإذا ما لقى بيدوّر برقم القاعة (عشان المختبرات 108 و208)
IndoorNode? _findRoom(IndoorMap map, String name) {
  final exact = map.findByName(name);
  if (exact != null) return exact;
  final num = _roomNumber(name);
  if (num == null) return null;
  final hits = map.destinations
      .where((n) => _roomNumber(n.name) == num || _roomNumber(n.id) == num)
      .toList();
  return hits.length == 1 ? hits.first : null; // لو أكثر من تطابق نخلي الطالب يختار
}

final Map<String, Future<IndoorMap>> _mapCache = {};

/// بتحمّل خريطة كل مبنى مرة وحدة وبتخزنها
Future<IndoorMap> loadIndoorMap(String asset) => _mapCache[asset] ??=
    rootBundle.loadString(asset).then(IndoorMap.fromJsonString);

/// أيقونة المكان: حسب الاسم أول (مكتبة / حمامات) وبعدين حسب النوع
IconData iconForNode(IndoorNode n) {
  if (n.name.contains('المكتبة')) return Icons.local_library_rounded;
  if (n.name.contains('حمامات')) return Icons.wc_rounded;
  return const {
        'room': Icons.meeting_room_rounded,
        'lab': Icons.computer_rounded,
        'office': Icons.badge_rounded,
        'entrance': Icons.door_front_door_rounded,
        'service': Icons.wc_rounded,
        'stairs': Icons.stairs_rounded,
        'elevator': Icons.elevator_rounded,
      }[n.type] ??
      Icons.place_rounded;
}

IconData _iconForStep(StepKind k) => switch (k) {
      StepKind.start => Icons.trip_origin_rounded,
      StepKind.walk => Icons.directions_walk_rounded,
      StepKind.turnLeft => Icons.turn_left_rounded,
      StepKind.turnRight => Icons.turn_right_rounded,
      StepKind.up => Icons.north_rounded,
      StepKind.down => Icons.south_rounded,
      StepKind.arrive => Icons.flag_rounded,
    };

/// شاشة الملاحة داخل المبنى (كل مبنى حسب mapAsset)
class IndoorMapScreen extends StatefulWidget {
  /// اسم القاعة من باقي التطبيق (جدول المحاضرات، الإشعارات، الخريطة الخارجية)
  final String? destinationName;
  final String? destinationId;
  final String? startId;

  /// ملف خريطة المبنى
  final String mapAsset;

  const IndoorMapScreen(
      {super.key,
      this.destinationName,
      this.destinationId,
      this.startId,
      this.mapAsset = kItMapAsset});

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
  bool _elevator = false;
  List<NavStep> _steps = const [];
  int? _step; // null = مش بوضع الملاحة
  bool _locating = false;
  IndoorNode? _myLocation; // المكان اللي حدده المستخدم من المخطط
  final _mapKey = GlobalKey();

  final TransformationController _viewer = TransformationController();
  late final AnimationController _draw = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));

  // الألوان من نفس باليت التطبيق (AppPal) عشان تتبدل مع الثيم
  AppPal get _p => AppPal.of(context);
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? const Color(0xFF01181E) : const Color(0xFFF2FFFB);
  Color get _surface => _p.surface;
  Color get _title => _p.title;
  Color get _sub => _p.sub;
  Color get _border => _p.border;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    // الخريطة مخزنة (cache)، فلازم نشيل "موقعي" عشان ما يضل للزيارة الجاية
    _map?.nodes.remove(_myLocationId);
    _viewer.dispose();
    _draw.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final map = await loadIndoorMap(widget.mapAsset);
      if (!mounted) return;
      map.nodes.remove(_myLocationId); // شيل أي موقع قديم

      final goal = widget.destinationId != null
          ? map.nodes[widget.destinationId]
          : widget.destinationName != null
              ? _findRoom(map, widget.destinationName!) // 👈 كان map.findByName
              : null;
      final start = map.nodes[widget.startId] ??
          map.destinations.firstWhere((n) => n.type == 'entrance',
              orElse: () => map.destinations.first);
      setState(() {
        _map = map;
        _start = start;
        _goal = goal;
        _floor = start.floor;
      });
      _recompute();

      // القاعة مش موجودة أو في أكثر من تطابق ← نفتح قائمة الاختيار مباشرة
      if (widget.destinationName != null && goal == null) {
        _toast(
            '"${widget.destinationName}" مش موجودة على الخريطة لسا، اختار الوجهة يدوياً');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pick(isStart: false);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _recompute() {
    final map = _map;
    if (map == null || _start == null || _goal == null) {
      setState(() {
        _route = null;
        _floor = _start?.floor ?? _floor;
        _viewer.value = Matrix4.identity();
      });
      return;
    }
    final route = findRoute(map, _start!.id, _goal!.id,
        avoidStairs: _elevator, avoidElevator: !_elevator);
    setState(() {
      _route = route;
      _floor = _start!.floor;
      _viewer.value = Matrix4.identity();
    });
    if (route == null) {
      _toast('ما في طريق بين النقطتين');
    } else {
      _focus();
    }
  }

  void _setFloor(int level) {
    if (level == _floor) return;
    setState(() {
      _floor = level;
      _viewer.value = Matrix4.identity();
    });
    if (_route != null) _focus();
  }

  void _fitLater(List<IndoorNode> Function() nodes) {
    Future.delayed(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) return;
      _viewer.value =
          fitRoute(box.size, _map!.floor(_floor).aspectRatio, nodes());
    });
  }

  void _focus() {
    _draw.forward(from: 0);
    _fitLater(() => [
          for (final seg in _route?.segmentsOn(_floor) ?? const []) ...seg
        ]);
  }

  void _showStep(int i) {
    final s = _steps[i];
    setState(() {
      _step = i;
      _floor = s.floor;
      _viewer.value = Matrix4.identity();
    });
    _draw.value = 1;
    _fitLater(() => s.focus);
  }

  void _toast(String msg) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    });
  }

  // ====================== اختيار النقاط ======================
  Future<T?> _sheet<T>(Widget child, {bool tall = false}) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: tall,
        backgroundColor: _surface,
        shape: _sheetShape,
        builder: (_) =>
            Directionality(textDirection: TextDirection.rtl, child: child),
      );

  Future<IndoorNode?> _choose(String title) => _sheet<IndoorNode>(
        _NodePickerSheet(
            map: _map!, title: title, titleColor: _title, subColor: _sub),
        tall: true,
      );

  Future<void> _pick({required bool isStart}) async {
    final picked = await _choose(isStart ? 'من وين بتبلش؟' : 'وين رايح؟');
    if (picked == null || !mounted) return;
    isStart ? _start = picked : _goal = picked;
    _recompute();
  }

  Widget _action(IconData icon, Color color, String text, VoidCallback onTap) =>
      ListTile(
        leading: Icon(icon, color: color),
        title: Text(text, style: TextStyle(color: _title)),
        onTap: onTap,
      );

  Future<void> _browse() async {
    final place = await _choose('أماكن المبنى');
    if (place == null || !mounted) return;
    final name = displayName(_map!, place);
    final goThere = await _sheet<bool>(Builder(
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _action(Icons.flag_rounded, _goalRed, 'روح إلى $name من…',
              () => Navigator.pop(ctx, true)),
          _action(Icons.trip_origin_rounded, _startGreen,
              'انطلق من $name إلى…', () => Navigator.pop(ctx, false)),
        ]),
      ),
    ));
    if (goThere == null || !mounted) return;
    final other = await _choose(goThere ? 'من وين بتبلش؟' : 'وين رايح؟');
    if (other == null || !mounted) return;
    _start = goThere ? other : place;
    _goal = goThere ? place : other;
    _recompute();
  }

  void _swap() {
    final t = _start;
    _start = _goal;
    _goal = t;
    _recompute();
  }

  bool get _hasMyLocation => _myLocation != null && _start == _myLocation;

  /// حدد موقعي ← إلغاء التحديد ← شيل الموقع المحدد
  void _toggleLocate() {
    if (_hasMyLocation) {
      _myLocation = null;
      _start = null;
      _map?.nodes.remove(_myLocationId);
      _recompute();
    } else {
      setState(() => _locating = !_locating);
    }
  }

  /// بتعمل نقطة "موقعي" على أقرب خط مشي للكبسة، وبتوصلها بطرفيه
  IndoorNode? _spotOnPath(IndoorMap map, Offset tap, Size size) {
    Offset px(IndoorNode n) => Offset(n.x * size.width, n.y * size.height);

    IndoorNode? from, to;
    var point = Offset.zero;
    double t = 0, length = 0, bestD = double.infinity;
    for (final a in map.nodesOn(_floor)) {
      if (a.id == _myLocationId) continue;
      for (final e in a.edges) {
        final b = map.nodes[e.to];
        if (b == null || b.id == _myLocationId || b.floor != _floor) continue;
        final ab = px(b) - px(a), ap = tap - px(a);
        if (ab.distanceSquared == 0) continue;
        final k = ((ap.dx * ab.dx + ap.dy * ab.dy) / ab.distanceSquared)
            .clamp(0.0, 1.0);
        final p = px(a) + ab * k;
        final d = (tap - p).distance;
        if (d < bestD) {
          bestD = d;
          from = a;
          to = b;
          point = p;
          t = k;
          length = e.distance;
        }
      }
    }
    if (from == null || to == null) return null;

    return map.nodes[_myLocationId] = IndoorNode(
      id: _myLocationId,
      floor: _floor,
      name: 'موقعي',
      type: 'corridor',
      x: point.dx / size.width,
      y: point.dy / size.height,
      group: null,
      edges: [
        IndoorEdge(from.id, length * t),
        IndoorEdge(to.id, length * (1 - t)),
      ],
    );
  }

  void _onMapTap(Offset local, Size size) {
    final map = _map;
    if (map == null || _step != null) return;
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
    final reach = 28 / _viewer.value.getMaxScaleOnAxis();
    if (_locating) {
      // كبسة على قاعة ← القاعة نفسها ، غير هيك ← نفس المكان على أقرب ممر
      final spot =
          best != null && bestD <= reach ? best : _spotOnPath(map, local, size);
      if (spot == null) return;
      _locating = false;
      _myLocation = spot;
      _start = spot;
      _recompute();
      return;
    }
    if (best == null || bestD > reach) return;
    final node = best;

    _sheet<void>(Builder(
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Icon(iconForNode(node), color: _title),
            title: Text(displayName(map, node),
                style: TextStyle(color: _title, fontWeight: FontWeight.w800)),
            subtitle: Text(map.floor(node.floor).name,
                style: TextStyle(color: _sub)),
          ),
          _action(Icons.flag_rounded, _goalRed, 'روح لهون', () {
            Navigator.pop(ctx);
            _goal = node;
            _recompute();
          }),
          _action(Icons.trip_origin_rounded, _startGreen,
              'أنا هون (ابدأ من هون)', () {
            Navigator.pop(ctx);
            _start = node;
            _recompute();
          }),
        ]),
      ),
    ));
  }

  // ====================== البناء ======================
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: cyberTeal,
          foregroundColor: aquaFoam,
          title: Text('الملاحة داخل ${_map?.buildingName ?? 'المبنى'}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        body: _body(),
      ),
    );
  }

  Widget _link(IconData icon, String text, VoidCallback onTap) =>
      TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: _title),
        label: Text(text, style: TextStyle(color: _title)),
      );

  Widget _body() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'ما قدرنا نحمّل الخريطة:\n$_error\n\n'
            'تأكد إنه ${widget.mapAsset} مضاف بـ pubspec.yaml',
            textAlign: TextAlign.center,
            style: TextStyle(color: _title),
          ),
        ),
      );
    }
    final map = _map;
    if (map == null) return const Center(child: CircularProgressIndicator());

    if (_step != null) {
      return NavView(
        map: _mapView(map),
        step: _steps[_step!],
        index: _step!,
        total: _steps.length,
        floorName: map.floor(_floor).name,
        onGo: _showStep,
        onExit: () {
          _step = null;
          _recompute();
        },
      );
    }

    return Column(
      children: [
        _pickers(),
        Wrap(alignment: WrapAlignment.center, children: [
          _link(Icons.category_rounded, 'تصفّح أماكن المبنى', _browse),
          _link(
              _hasMyLocation
                  ? Icons.location_off_rounded
                  : Icons.my_location_rounded,
              _locating
                  ? 'اكبس على مكانك (أو هون للإلغاء)'
                  : _hasMyLocation
                      ? 'إلغاء موقعي المحدد'
                      : 'حدد موقعي',
              _toggleLocate),
        ]),
        _floorTabs(map),
        Expanded(
          child: Column(
            children: [
              Flexible(
                child: AspectRatio(
                  aspectRatio: map.floor(_floor).aspectRatio,
                  child: _mapView(map),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: MapLegend(textColor: _title),
              ),
            ],
          ),
        ),
        if (_route != null &&
            _route!.floors.length > 1 &&
            map.hasElevator) // في مباني ما فيها مصعد
          Wrap(spacing: 8, children: [
            for (final lift in [false, true])
              ChoiceChip(
                label: Text(lift ? 'مصعد' : 'درج'),
                selected: _elevator == lift,
                onSelected: (_) {
                  _elevator = lift;
                  _recompute();
                },
              ),
          ]),
        if (_route != null) _summary(map, _route!),
      ],
    );
  }

  Widget _pickers() {
    Widget field(String label, IndoorNode? n, Color dot, bool isStart) =>
        InkWell(
          onTap: () => _pick(isStart: isStart),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Row(children: [
              Icon(Icons.circle, size: 12, color: dot),
              const SizedBox(width: 10),
              Text('$label  ', style: TextStyle(color: _sub, fontSize: 13)),
              Expanded(
                child: Text(
                  n == null ? 'اختار…' : displayName(_map!, n),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: _title,
                      fontWeight: FontWeight.w700,
                      fontSize: 15),
                ),
              ),
            ]),
          ),
        );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Row(children: [
        Expanded(
          child: Column(children: [
            field('من', _start, _startGreen, true),
            Divider(height: 1, color: _border),
            field('إلى', _goal, _goalRed, false),
          ]),
        ),
        IconButton(
          tooltip: 'بدّل',
          onPressed: _swap,
          icon: Icon(Icons.swap_vert_rounded, color: _title),
        ),
      ]),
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
                selectedColor: _isDark ? aquaFoam : cyberTeal,
                backgroundColor: _surface,
                side: BorderSide(color: _border),
                label: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    f.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: f.level == _floor
                          ? (_isDark ? cyberTeal : aquaFoam)
                          : _title,
                    ),
                  ),
                  if (onRoute.contains(f.level)) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.circle, size: 8, color: _routeBlue),
                  ],
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mapView(IndoorMap map) {
    final floor = map.floor(_floor);
    return ClipRect(
      key: _mapKey,
      child: InteractiveViewer(
        transformationController: _viewer,
        minScale: 1,
        maxScale: 6,
        boundaryMargin: const EdgeInsets.all(60),
        child: Center(
          child: AspectRatio(
            aspectRatio: floor.aspectRatio,
            child: LayoutBuilder(builder: (context, c) {
              final size = c.biggest;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _onMapTap(d.localPosition, size),
                child: Stack(fit: StackFit.expand, children: [
                  _floorImage(floor),
                  AnimatedBuilder(
                    animation: _viewer,
                    builder: (_, __) => CustomPaint(
                      painter: LabelsPainter(
                          map, _floor, _viewer.value.getMaxScaleOnAxis()),
                    ),
                  ),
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
                        dotColor: _isDark ? aquaFoam : cyberTeal,
                      ),
                    ),
                  ),
                ]),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _floorImage(IndoorFloor floor) {
    final placeholder = ColoredBox(
      color: _surface,
      child: Center(
        child: Text('صورة المخطط مش موجودة\n${floor.image ?? ''}',
            textAlign: TextAlign.center,
            style: TextStyle(color: _sub, fontSize: 12)),
      ),
    );
    if (floor.image == null) return placeholder;
    return Image.asset(floor.image!,
        fit: BoxFit.fill, errorBuilder: (_, __, ___) => placeholder);
  }

  Widget _summary(IndoorMap map, IndoorRoute route) {
    final minutes = (route.eta.inSeconds / 60).ceil().clamp(1, 999);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          18, 10, 18, 10 + MediaQuery.of(context).padding.bottom),
      color: _surface,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          const Icon(Icons.directions_walk_rounded, color: _routeBlue),
          const SizedBox(width: 6),
          Text('$minutes د  •  ${route.distance.round()} م تقريباً',
              style: TextStyle(
                  color: _title, fontWeight: FontWeight.w800, fontSize: 16)),
          const Spacer(),
          _link(Icons.list_rounded, 'الخطوات', () => _showSteps(route)),
        ]),
        if (route.floors.length > 1)
          Text(route.floors.map((f) => map.floor(f).name).join('  ←  '),
              style: TextStyle(color: _sub, fontSize: 12.5)),
        // زر "كمّل على الطابق التالي" لو ما كنا بآخر طابق
        if (route.floors.contains(_floor) && route.floors.last != _floor)
          _link(
            Icons.layers_rounded,
            'كمّل على ${map.floor(route.floors[route.floors.indexOf(_floor) + 1]).name}',
            () => _setFloor(route.floors[route.floors.indexOf(_floor) + 1]),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: cyberTeal, foregroundColor: aquaFoam),
            icon: const Icon(Icons.navigation_rounded),
            label: const Text('ابدأ الملاحة'),
            onPressed: () {
              _steps = buildNavSteps(map, route);
              if (_steps.isNotEmpty) _showStep(0);
            },
          ),
        ),
      ]),
    );
  }

  void _showSteps(IndoorRoute route) {
    final steps = friendlySteps(route);
    _sheet<void>(
      Builder(
        builder: (ctx) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.6,
          child: ListView.builder(
            itemCount: steps.length,
            itemBuilder: (_, i) {
              final s = steps[i];
              return _action(_iconForStep(s.kind), _routeBlue, s.text, () {
                Navigator.pop(ctx);
                _setFloor(s.floor);
              });
            },
          ),
        ),
      ),
      tall: true,
    );
  }
}

// ====================== الرسم فوق المخطط ======================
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
    // أيقونة لكل مكان حسب نوعه (فوق الاسم شوي)
    for (final n in map.nodesOn(floor)) {
      if (!n.isDestination) continue;
      _badge(canvas, _p(n, size) - const Offset(0, 6), iconForNode(n),
          radius: 8,
          fill: dotColor.withAlpha(210),
          color: dotColor.computeLuminance() > 0.5 ? cyberTeal : Colors.white);
    }

    final r = route;
    if (r != null) {
      // المسار، بيترسم تدريجياً حسب progress
      final path = Path();
      for (final seg in r.segmentsOn(floor)) {
        path.moveTo(_p(seg.first, size).dx, _p(seg.first, size).dy);
        for (final n in seg.skip(1)) {
          final o = _p(n, size);
          path.lineTo(o.dx, o.dy);
        }
      }
      final drawn = _partial(path, progress);
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(
          drawn,
          line
            ..color = Colors.white
            ..strokeWidth = 9);
      canvas.drawPath(
          drawn,
          line
            ..color = _routeBlue
            ..strokeWidth = 5);

      // أماكن تغيير الطابق على هالطابق
      for (int i = 0; i + 1 < r.nodes.length; i++) {
        final a = r.nodes[i], b = r.nodes[i + 1];
        if (a.floor == b.floor) continue;
        if (a.floor == floor) {
          _badge(canvas, _p(a, size),
              b.floor > a.floor ? Icons.north_rounded : Icons.south_rounded);
        } else if (b.floor == floor &&
            (i + 2 >= r.nodes.length || r.nodes[i + 2].floor == floor)) {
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
    var left = metrics.fold<double>(0, (s, m) => s + m.length) * t;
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

  void _badge(Canvas c, Offset o, IconData icon,
      {double radius = 13,
      Color fill = _routeBlue,
      Color color = Colors.white}) {
    c.drawCircle(o, radius, Paint()..color = fill);
    final tp = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: radius * 1.25,
          color: color,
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

// ====================== قائمة اختيار مكان ======================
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

  static const _groups = {
    'entrance': 'المداخل',
    'room': 'القاعات',
    'lab': 'المختبرات',
    'office': 'المكاتب',
    'service': 'الحمامات والخدمات',
  };

  Widget _place(IndoorNode n) => ListTile(
        leading: Icon(iconForNode(n), color: widget.titleColor),
        title: Text(displayName(widget.map, n),
            style: TextStyle(color: widget.titleColor)),
        subtitle: Text(widget.map.floor(n.floor).name,
            style: TextStyle(color: widget.subColor)),
        onTap: () => Navigator.pop(context, n),
      );

  List<Widget> _grouped() {
    final all = widget.map.destinations;
    List<IndoorNode> of(int floor, String type) =>
        all.where((n) => n.floor == floor && n.type == type).toList();

    return [
      for (final f in widget.map.floors)
        ExpansionTile(
          title: Text(f.name,
              style: TextStyle(
                  color: widget.titleColor, fontWeight: FontWeight.w800)),
          children: [
            for (final g in _groups.entries)
              if (of(f.level, g.key).isNotEmpty)
                ExpansionTile(
                  tilePadding:
                      const EdgeInsetsDirectional.only(start: 32, end: 16),
                  title: Text('${g.value} (${of(f.level, g.key).length})',
                      style: TextStyle(color: widget.titleColor)),
                  children: of(f.level, g.key).map(_place).toList(),
                ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final results = _q.trim().isEmpty
        ? _grouped()
        : widget.map.search(_q).map(_place).toList();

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
                    fontWeight: FontWeight.w800)),
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                decoration: InputDecoration(
                  hintText: 'دوّر: 203 ، مختبر 4 ، مكتب…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Text('ما في نتائج',
                          style: TextStyle(color: widget.subColor)))
                  : ListView(children: results),
            ),
          ],
        ),
      ),
    );
  }
}