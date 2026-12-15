import 'dart:convert';
import 'dart:math' as math;

/// أنواع العقد اللي بتنفع تكون بداية أو وجهة (مش ممرات ولا درج)
const Set<String> kDestinationTypes = {
  'room',
  'lab',
  'office',
  'entrance',
  'service',
};

/// بتوحّد النص للبحث: حروف صغيرة، بدون مسافات أو شرطات، وتوحيد الهمزات والتاء المربوطة
String normalizeArabic(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[\s\-_]+'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

/// أول رقم بالاسم: "قاعه 203" → 203 ، "it-lab 01" → 1
int? numberIn(String s) {
  final m = RegExp(r'\d+').firstMatch(s);
  return m == null ? null : int.parse(m.group(0)!);
}

class IndoorFloor {
  final String id;
  final int level;
  final String name;

  /// مسار صورة المخطط بالـ assets (ممكن تكون null)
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

  /// بالمتر (أو "متر مكافئ" للدرج والمصعد)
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

  /// مكان النقطة على صورة الطابق كنسبة من 0 لـ 1
  final double x;
  final double y;

  /// الدرج نفسه بكل الطوابق إله نفس الـ group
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
  final List<IndoorFloor> floors; // مرتبة حسب level
  final Map<String, IndoorNode> nodes;

  /// أقل تكلفة للانتقال طابق واحد (بنستخدمها بتقدير A*)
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

  /// في مصعد بالمبنى؟
  bool get hasElevator => nodes.values.any((n) => n.type == 'elevator');

  IndoorFloor floor(int level) => floors.firstWhere((f) => f.level == level);

  Iterable<IndoorNode> nodesOn(int level) =>
      nodes.values.where((n) => n.floor == level);

  /// كل الأماكن اللي بتنفع وجهة، مرتبة: الطابق ثم النوع ثم الرقم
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

  /// بحث بالاسم أو الرقم أو اسم الطابق
  List<IndoorNode> search(String query) {
    final q = normalizeArabic(query);
    if (q.isEmpty) return destinations;
    return destinations
        .where((n) =>
            normalizeArabic(n.name).contains(q) ||
            normalizeArabic(floor(n.floor).name).contains(q))
        .toList();
  }

  /// بتلاقي العقدة المقابلة لاسم قاعة من باقي التطبيق.
  /// أول إشي تطابق كامل بالاسم، بعدين نفس الرقم ونفس النوع
  /// (مثلاً "it-smart 101" ← "قاعه 101" ، "it-lab 01" ← "مختبر 1").
  /// 👈 جديد: إذا الطالب ما ذكر النوع ("it-smart 108") بنجرب القاعات والمختبرات.
  IndoorNode? findByName(String name) {
    final q = normalizeArabic(name);
    for (final n in destinations) {
      if (normalizeArabic(n.name) == q) return n;
    }

    final number = numberIn(name);
    if (number == null) return null;
    final lower = name.toLowerCase();
    final explicitLab = lower.contains('lab') || name.contains('مختبر');
    final explicitOffice = lower.contains('office') || name.contains('مكتب');
    final type = explicitLab
        ? 'lab'
        : explicitOffice
            ? 'office'
            : 'room';

    var matches = destinations
        .where((n) => n.type == type && numberIn(n.name) == number)
        .toList();

    // "it-smart 108" ← مختبر 108 (لما الطالب ما ذكر النوع)
    if (matches.isEmpty && !explicitLab && !explicitOffice) {
      matches = destinations
          .where((n) =>
              (n.type == 'room' || n.type == 'lab') &&
              numberIn(n.name) == number)
          .toList();
    }
    return matches.length == 1 ? matches.first : null;
  }

  /// المسافة الأفقية بالمتر بين نقطتين على نفس الطابق
  double planarMeters(IndoorNode a, IndoorNode b) {
    final f = floor(a.floor);
    final dx = (a.x - b.x) * f.imageWidth * f.metersPerPixel;
    final dy = (a.y - b.y) * f.imageHeight * f.metersPerPixel;
    return math.sqrt(dx * dx + dy * dy);
  }
}