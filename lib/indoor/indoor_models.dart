import 'dart:convert';
import 'dart:math' as math;

/// ╪ú┘å┘ê╪º╪╣ ╪º┘ä╪╣┘é╪» ╪º┘ä┘ä┘è ╪¿╪¬┘å┘ü╪╣ ╪¬┘â┘ê┘å ╪¿╪»╪º┘è╪⌐ ╪ú┘ê ┘ê╪¼┘ç╪⌐ (┘à╪┤ ┘à┘à╪▒╪º╪¬ ┘ê┘ä╪º ╪»╪▒╪¼)
const Set<String> kDestinationTypes = {
  'room',
  'lab',
  'office',
  'entrance',
  'service',
};

/// ╪¿╪¬┘ê╪¡┘æ╪» ╪º┘ä┘å╪╡ ┘ä┘ä╪¿╪¡╪½: ╪¡╪▒┘ê┘ü ╪╡╪║┘è╪▒╪⌐╪î ╪¿╪»┘ê┘å ┘à╪│╪º┘ü╪º╪¬ ╪ú┘ê ╪┤╪▒╪╖╪º╪¬╪î ┘ê╪¬┘ê╪¡┘è╪» ╪º┘ä┘ç┘à╪▓╪º╪¬ ┘ê╪º┘ä╪¬╪º╪í ╪º┘ä┘à╪▒╪¿┘ê╪╖╪⌐
String normalizeArabic(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[\s\-_]+'), '')
    .replaceAll(RegExp('[╪ú╪Ñ╪ó]'), '╪º')
    .replaceAll('╪⌐', '┘ç')
    .replaceAll('┘ë', '┘è');

/// ╪ú┘ê┘ä ╪▒┘é┘à ╪¿╪º┘ä╪º╪│┘à: "┘é╪º╪╣┘ç 203" ΓåÆ 203 ╪î "it-lab 01" ΓåÆ 1
int? numberIn(String s) {
  final m = RegExp(r'\d+').firstMatch(s);
  return m == null ? null : int.parse(m.group(0)!);
}

class IndoorFloor {
  final String id;
  final int level;
  final String name;

  /// ┘à╪│╪º╪▒ ╪╡┘ê╪▒╪⌐ ╪º┘ä┘à╪«╪╖╪╖ ╪¿╪º┘ä┘Ç assets (┘à┘à┘â┘å ╪¬┘â┘ê┘å null)
  final String? image;
  final double imageWidth;
  final double imageHeight;
  final double metersPerPixel;

  const IndoorFloor({
    required this.id,
    required this.level,
    required this.name,
    required this.image,
    required this.imageWidth,
    required this.imageHeight,
    required this.metersPerPixel,
  });

  double get aspectRatio => imageWidth / imageHeight;

  factory IndoorFloor.fromJson(Map<String, dynamic> j) => IndoorFloor(
        id: j['id'] as String,
        level: (j['level'] as num).toInt(),
        name: j['name'] as String,
        image: j['image'] as String?,
        imageWidth: (j['imageWidth'] as num).toDouble(),
        imageHeight: (j['imageHeight'] as num).toDouble(),
        metersPerPixel: (j['metersPerPixel'] as num).toDouble(),
      );
}

class IndoorEdge {
  final String to;

  /// ╪¿╪º┘ä┘à╪¬╪▒ (╪ú┘ê "┘à╪¬╪▒ ┘à┘â╪º┘ü╪ª" ┘ä┘ä╪»╪▒╪¼ ┘ê╪º┘ä┘à╪╡╪╣╪»)
  final double distance;

  const IndoorEdge(this.to, this.distance);

  factory IndoorEdge.fromJson(Map<String, dynamic> j) =>
      IndoorEdge(j['to'] as String, (j['distance'] as num).toDouble());
}

class IndoorNode {
  final String id;
  final int floor;
  final String name;

  /// room | lab | office | entrance | corridor | stairs | elevator ...
  final String type;

  /// ┘à┘â╪º┘å ╪º┘ä┘å┘é╪╖╪⌐ ╪╣┘ä┘ë ╪╡┘ê╪▒╪⌐ ╪º┘ä╪╖╪º╪¿┘é ┘â┘å╪│╪¿╪⌐ ┘à┘å 0 ┘ä┘Ç 1
  final double x;
  final double y;

  /// ╪º┘ä╪»╪▒╪¼ ┘å┘ü╪│┘ç ╪¿┘â┘ä ╪º┘ä╪╖┘ê╪º╪¿┘é ╪Ñ┘ä┘ç ┘å┘ü╪│ ╪º┘ä┘Ç group
  final String? group;
  final List<IndoorEdge> edges;

  const IndoorNode({
    required this.id,
    required this.floor,
    required this.name,
    required this.type,
    required this.x,
    required this.y,
    required this.group,
    required this.edges,
  });

  bool get isDestination => kDestinationTypes.contains(type);
  bool get isFloorLink => type == 'stairs' || type == 'elevator';

  factory IndoorNode.fromJson(Map<String, dynamic> j) => IndoorNode(
        id: j['id'] as String,
        floor: (j['floor'] as num).toInt(),
        name: j['name'] as String,
        type: j['type'] as String,
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        group: j['group'] as String?,
        edges: [
          for (final e in (j['edges'] as List? ?? const []))
            IndoorEdge.fromJson(e as Map<String, dynamic>),
        ],
      );

  @override
  String toString() => '$id($name)';
}

class IndoorMap {
  final String buildingName;
  final List<IndoorFloor> floors; // ┘à╪▒╪¬╪¿╪⌐ ╪¡╪│╪¿ level
  final Map<String, IndoorNode> nodes;

  /// ╪ú┘é┘ä ╪¬┘â┘ä┘ü╪⌐ ┘ä┘ä╪º┘å╪¬┘é╪º┘ä ╪╖╪º╪¿┘é ┘ê╪º╪¡╪» (╪¿┘å╪│╪¬╪«╪»┘à┘ç╪º ╪¿╪¬┘é╪»┘è╪▒ A*)
  final double minFloorLinkCost;

  IndoorMap._(this.buildingName, this.floors, this.nodes, this.minFloorLinkCost);

  factory IndoorMap.fromJsonString(String source) =>
      IndoorMap.fromJson(jsonDecode(source) as Map<String, dynamic>);

  factory IndoorMap.fromJson(Map<String, dynamic> j) {
    final b = j['building'] as Map<String, dynamic>;
    final floors = [
      for (final f in b['floors'] as List)
        IndoorFloor.fromJson(f as Map<String, dynamic>),
    ]..sort((a, c) => a.level.compareTo(c.level));

    final nodes = <String, IndoorNode>{
      for (final n in j['nodes'] as List)
        (n as Map<String, dynamic>)['id'] as String: IndoorNode.fromJson(n),
    };

    final costs = (j['floorLinkCost'] as Map<String, dynamic>? ?? const {})
        .values
        .map((v) => (v as num).toDouble());
    final minCost = costs.isEmpty ? 0.0 : costs.reduce(math.min);

    return IndoorMap._(b['name'] as String, floors, nodes, minCost);
  }

  IndoorFloor floor(int level) => floors.firstWhere((f) => f.level == level);

  Iterable<IndoorNode> nodesOn(int level) =>
      nodes.values.where((n) => n.floor == level);

  /// ┘â┘ä ╪º┘ä╪ú┘à╪º┘â┘å ╪º┘ä┘ä┘è ╪¿╪¬┘å┘ü╪╣ ┘ê╪¼┘ç╪⌐╪î ┘à╪▒╪¬╪¿╪⌐: ╪º┘ä╪╖╪º╪¿┘é ╪½┘à ╪º┘ä┘å┘ê╪╣ ╪½┘à ╪º┘ä╪▒┘é┘à
  List<IndoorNode> get destinations {
    const order = ['entrance', 'room', 'lab', 'office', 'service'];
    final list = nodes.values.where((n) => n.isDestination).toList();
    list.sort((a, b) {
      final f = a.floor.compareTo(b.floor);
      if (f != 0) return f;
      final t = order.indexOf(a.type).compareTo(order.indexOf(b.type));
      if (t != 0) return t;
      final na = numberIn(a.name) ?? 0, nb = numberIn(b.name) ?? 0;
      if (na != nb) return na.compareTo(nb);
      return a.name.compareTo(b.name);
    });
    return list;
  }

  /// ╪¿╪¡╪½ ╪¿╪º┘ä╪º╪│┘à ╪ú┘ê ╪º┘ä╪▒┘é┘à ╪ú┘ê ╪º╪│┘à ╪º┘ä╪╖╪º╪¿┘é
  List<IndoorNode> search(String query) {
    final q = normalizeArabic(query);
    if (q.isEmpty) return destinations;
    return destinations
        .where((n) =>
            normalizeArabic(n.name).contains(q) ||
            normalizeArabic(floor(n.floor).name).contains(q))
        .toList();
  }

  /// ╪¿╪¬┘ä╪º┘é┘è ╪º┘ä╪╣┘é╪»╪⌐ ╪º┘ä┘à┘é╪º╪¿┘ä╪⌐ ┘ä╪º╪│┘à ┘é╪º╪╣╪⌐ ┘à┘å ╪¿╪º┘é┘è ╪º┘ä╪¬╪╖╪¿┘è┘é.
  /// ╪ú┘ê┘ä ╪Ñ╪┤┘è ╪¬╪╖╪º╪¿┘é ┘â╪º┘à┘ä ╪¿╪º┘ä╪º╪│┘à╪î ╪¿╪╣╪»┘è┘å ┘å┘ü╪│ ╪º┘ä╪▒┘é┘à ┘ê┘å┘ü╪│ ╪º┘ä┘å┘ê╪╣
  /// (┘à╪½┘ä╪º┘ï "it-smart 101" ΓåÉ "┘é╪º╪╣┘ç 101" ╪î "it-lab 01" ΓåÉ "┘à╪«╪¬╪¿╪▒ 1").
  IndoorNode? findByName(String name) {
    final q = normalizeArabic(name);
    for (final n in destinations) {
      if (normalizeArabic(n.name) == q) return n;
    }

    final number = numberIn(name);
    if (number == null) return null;
    final lower = name.toLowerCase();
    final type = (lower.contains('lab') || name.contains('┘à╪«╪¬╪¿╪▒'))
        ? 'lab'
        : (lower.contains('office') || name.contains('┘à┘â╪¬╪¿'))
            ? 'office'
            : 'room';

    final matches = destinations
        .where((n) => n.type == type && numberIn(n.name) == number)
        .toList();
    return matches.length == 1 ? matches.first : null;
  }

  /// ╪º┘ä┘à╪│╪º┘ü╪⌐ ╪º┘ä╪ú┘ü┘é┘è╪⌐ ╪¿╪º┘ä┘à╪¬╪▒ ╪¿┘è┘å ┘å┘é╪╖╪¬┘è┘å ╪╣┘ä┘ë ┘å┘ü╪│ ╪º┘ä╪╖╪º╪¿┘é
  double planarMeters(IndoorNode a, IndoorNode b) {
    final f = floor(a.floor);
    final dx = (a.x - b.x) * f.imageWidth * f.metersPerPixel;
    final dy = (a.y - b.y) * f.imageHeight * f.metersPerPixel;
    return math.sqrt(dx * dx + dy * dy);
  }
}
