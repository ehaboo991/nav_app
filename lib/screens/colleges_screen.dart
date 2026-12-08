import 'dart:convert'; // قراءة ملف الـ JSON
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_animate/flutter_animate.dart'; // حركة الظهور واحد ورا الثاني
import 'college_data.dart';
import 'favourite_screen.dart';
import 'it_college_screen.dart';
import 'engineering_screen.dart';
import 'buisness.dart'; // صفحة كلية الأعمال
import 'science2 .dart'; // صفحة كلية العلوم 2
import 'science1.dart'; // صفحة كلية العلوم 1
import 'medicine.dart'; // صفحة كلية الطب
import 'lit.dart'; // صفحة كلية الآداب
import 'dent.dart'; // صفحة كلية طب الأسنان
import 'pharm.dart'; // صفحة كلية الصيدلة
import 'sh_hq.dart'; // صفحة كلية الشريعة والحقوق
import 'tarb.dart'; // صفحة كلية العلوم التربوية
import 'sport.dart'; // صفحة كلية علوم الرياضة

const Color _cyberTeal = Color(0xFF03303B);
const Color _aquaFoam = Color(0xFF96FCDF);

/// انتقال بطيء عند فتح صفحة الكلية
const Duration _slowDuration = Duration(milliseconds: 400); // غيّر الرقم حسب ذوقك

/// ظهور الكروت واحد ورا الثاني (Staggered)
const int _staggerMs = 250; // الفاصل بين كل كرت والتاني (زيدو لو بدك أبطأ)
const int _staggerMaxItems = 10; // آخر كرت بياخد تأخير، الباقي بيظهر معه

Route<T> _slowRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: _slowDuration,
    reverseTransitionDuration: _slowDuration,
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
      child: child,
    ),
  );
}

/// صور الكليات (اختياري): اربط اسم الكلية بمسار الصورة.
/// إذا الكلية مش موجودة هون بتظهر خلفية متدرجة مع أيقونتها.
/// لا تنسى تضيف الصور في pubspec.yaml تحت assets.
const Map<String, String> _photos = {
  // 'كلية الأعمال': 'image/buisness.jpeg', // تم إلغاء الصورة
  // 'كلية الهندسة': 'assets/colleges/engineering.jpg',
  // 'كلية الطب البشري': 'assets/colleges/medicine.jpg',
};

const List<List<Color>> _grads = [
  [Color(0xFF03303B), Color(0xFF0A6475)],
  [Color(0xFF0A6475), Color(0xFF1FA39A)],
  [Color(0xFF05505F), Color(0xFF2A7F85)],
  [Color(0xFF042A33), Color(0xFF0B7F88)],
];

/// الكليات المخفية من الشاشة (بتنحذف أي كلية اسمها فيه وحدة من هالكلمات).
const List<String> _hiddenKeywords = [
  'الزراعة',
  'التمريض',
  'الاجتماعية',
  'العلوم الطبية المساندة',
];

enum _Sort { normal, name }

/// مسار ملف الداتا (لازم يكون مضاف بـ pubspec.yaml تحت assets)
const String _dataAsset = 'assets/data/all_colleges.json';

/// مكان واحد (قاعة، مختبر، مكتب...) جوا كلية، مأخوذ من ملف الـ JSON.
class _PlaceEntry {
  /// اسم المكان كما بيظهر على الكرت
  final String text;

  /// الطابق / القسم
  final String floor;

  /// نص إضافي للبحث فقط (ملاحظات، أسماء دكاترة...)
  final String extra;

  const _PlaceEntry(this.text, this.floor, [this.extra = '']);
}

class CollegesScreen extends StatefulWidget {
  const CollegesScreen({super.key});

  @override
  State<CollegesScreen> createState() => _CollegesScreenState();
}

class _CollegesScreenState extends State<CollegesScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  _Sort _sort = _Sort.normal;
  bool _grid = true;

  /// فهرس الأماكن: مفتاحه page_class لكل كلية (بيتحمّل من الـ JSON)
  Map<String, List<_PlaceEntry>> _places = {};

  @override
  void initState() {
    super.initState();
    _loadPlaces();
  }

  Future<void> _loadPlaces() async {
    try {
      final raw = await rootBundle.loadString(_dataAsset);
      final data = jsonDecode(raw);
      final map = <String, List<_PlaceEntry>>{};
      for (final c in (data['colleges'] as List)) {
        final key = c['page_class'];
        if (key is String) map[key] = _entriesOf(c);
      }
      if (!mounted) return;
      setState(() => _places = map);
    } catch (e) {
      debugPrint('Failed to load places index from $_dataAsset: $e');
    }
  }

  /// بيحوّل بيانات كلية من الـ JSON لقائمة أماكن قابلة للبحث.
  List<_PlaceEntry> _entriesOf(dynamic c) {
    final out = <_PlaceEntry>[];
    final seen = <String>{};
    void add(String text, String floor, [String extra = '']) {
      if (seen.add('$text|$floor|$extra')) {
        out.add(_PlaceEntry(text, floor, extra));
      }
    }

    final rangeNote = RegExp(r'^من \d+ إلى \d+$');
    final floors = c['floors'];

    if (floors is List) {
      for (final fl in floors) {
        final f = '${fl['name']}';
        for (final p in (fl['places'] as List)) {
          final t = '${p['title']}';
          final note = '${p['note'] ?? ''}';
          final type = '${p['type'] ?? ''}';
          var extra = rangeNote.hasMatch(note) ? '' : note;
          if (type.isNotEmpty) extra = '$extra $type'.trim();
          add(t, f, extra);

          for (final h in (p['halls'] as List? ?? const [])) {
            final hall = '$h';
            if (t.startsWith('قاعات')) {
              add('قاعة $hall', f);
            } else if (!t.contains(hall)) {
              add('$t $hall', f);
            }
          }
        }
      }
    } else if (c['sections'] is List) {
      // كلية الرياضة: تابات ومجموعات بدل طوابق
      for (final s in (c['sections'] as List)) {
        for (final g in (s['groups'] as List)) {
          final label = '${g['label'] ?? ''}';
          final f = label.isEmpty ? '${s['tab']}' : '${s['tab']} – $label';
          for (final pl in (g['places'] as List)) {
            add('$pl', f);
          }
        }
      }
    }
    return out;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // ---------- الثيم ----------
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? const Color(0xFF01181E) : const Color(0xFFF2FFFB);
  Color get _surface => _isDark ? const Color(0xFF042A33) : Colors.white;
  Color get _title => _isDark ? _aquaFoam : _cyberTeal;
  Color get _sub =>
      _isDark ? _aquaFoam.withAlpha(170) : const Color(0xFF2A7F85);
  Color get _border =>
      _isDark ? _aquaFoam.withAlpha(45) : _aquaFoam.withAlpha(150);
  Color get _tileBg =>
      _isDark ? _aquaFoam.withAlpha(28) : _aquaFoam.withAlpha(85);
  Color get _shadow => Colors.black.withAlpha(_isDark ? 80 : 22);

  // ---------- دمج الشريعة والحقوق بكرت واحد (نفس المبنى) ----------

  /// توحيد الحروف العربية (همزات، ة/ه، ى/ي، تشكيل، تطويل، مسافات)
  /// وتحويل الأرقام العربية (٠-٩) لإنجليزية.
  String _norm(String s) {
    var r = s
        .replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '')
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    for (int i = 0; i < arabicDigits.length; i++) {
      r = r.replaceAll(arabicDigits[i], '$i');
    }
    return r.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _isSharia(College c) => _norm(c.nameAr).contains('الشريعه');

  bool _isLaw(College c) {
    final n = _norm(c.nameAr);
    return n.contains('الحقوق') && !n.contains('الشريعه');
  }

  /// الحقوق بتنخفي فقط إذا كلية الشريعة موجودة (عشان تندمج معها).
  bool get _hasSharia => colleges.any(_isSharia);

  bool get _merged => _hasSharia && colleges.any(_isLaw);

  String _nameAr(College c) =>
      (_isSharia(c) && _merged) ? 'كلية الشريعة والحقوق' : c.nameAr;

  String _nameEn(College c) =>
      (_isSharia(c) && _merged) ? 'Faculty of Sharia & Law' : c.nameEn;

  /// نص البحث: كرت الشريعة والحقوق بيطابق اسم الكليتين.
  String _searchText(College c) {
    final b =
        StringBuffer('${c.nameAr} ${c.nameEn} ${_nameAr(c)} ${_nameEn(c)}');
    if (_isSharia(c)) {
      for (final l in colleges.where(_isLaw)) {
        b.write(' ${l.nameAr} ${l.nameEn}');
      }
    }
    return _norm(b.toString()).toLowerCase();
  }

  // ---------- البحث عن قاعة / مكان جوا الكليات ----------

  /// بيرجّع مفتاح فهرس الأماكن (اسم صفحة تفاصيل الكلية) للكلية،
  /// بنفس ترتيب الشروط المستخدم بـ _openCollege.
  String? _pageKey(College c) {
    final name = c.nameAr
        .replaceAll('٢', '2')
        .replaceAll('١', '1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (name == 'كلية تكنولوجيا المعلومات') return 'ItCollegeDetailsPage';
    if (name == 'كلية الهندسة') return 'EngineeringCollegeDetailsPage';
    if (name.contains('الرياضة') || name.contains('الرياضه')) {
      return 'SportCollegeDetailsPage';
    }
    if (name.contains('الأعمال') || name.contains('الاعمال')) {
      return 'BusinessCollegeDetailsPage';
    }
    if (name.contains('العلوم') && name.contains('2')) {
      return 'ScienceCollege2DetailsPage';
    }
    if (name.contains('العلوم') && name.contains('1')) {
      return 'ScienceCollege1DetailsPage';
    }
    if (name.contains('الصيدلة') || name.contains('الصيدله')) {
      return 'PharmacyCollegeDetailsPage';
    }
    if (name
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .contains('الاسنان')) {
      return 'DentistryCollegeDetailsPage';
    }
    if (name.contains('الطب')) return 'MedicineCollegeDetailsPage';
    if (name
        .replaceAll('آ', 'ا')
        .replaceAll('أ', 'ا')
        .contains('الاداب')) {
      return 'ArtsCollegeDetailsPage';
    }
    if (name.contains('التربية') ||
        name.contains('التربيه') ||
        name.contains('العلوم التربوية') ||
        name.contains('العلوم التربويه')) {
      return 'EducationCollegeDetailsPage';
    }
    if (_isSharia(c)) return 'ShariaLawCollegeDetailsPage';
    return null;
  }

  /// كل كلمة بالبحث لازم تتوفر بالنص. الأرقام بتطابق بداية رقم القاعة
  /// (يعني "10" بتجيب 100 و 101 و 105... بس مش 210).
  bool _matchesTokens(String text, List<String> tokens) {
    final nums =
        RegExp(r'\d+').allMatches(text).map((m) => m.group(0)!).toList();
    final digitsOnly = RegExp(r'^\d+$');
    return tokens.every((t) {
      if (digitsOnly.hasMatch(t)) return nums.any((n) => n.startsWith(t));
      return text.contains(t);
    });
  }

  /// الأماكن (قاعات، مختبرات، مكاتب...) داخل الكلية اللي بتطابق نص البحث.
  List<_PlaceEntry> _placeHits(College c) {
    final q = _norm(_query).toLowerCase();
    if (q.isEmpty) return const [];
    final key = _pageKey(c);
    if (key == null) return const [];
    final entries = _places[key];
    if (entries == null) return const [];

    final tokens = q.split(' ').where((t) => t.isNotEmpty).toList();
    final hits = <_PlaceEntry>[];
    for (final e in entries) {
      final text = _norm('${e.text} ${e.extra}').toLowerCase();
      if (_matchesTokens(text, tokens)) hits.add(e);
    }
    return hits;
  }

  /// الكليات بعد استبعاد المخفية ودمج الحقوق مع الشريعة.
  List<College> get _visible => colleges
      .where((c) =>
          !_hiddenKeywords.any((k) => _norm(c.nameAr).contains(_norm(k))))
      .where((c) => !(_hasSharia && _isLaw(c)))
      .toList();

  List<College> get _filtered {
    final q = _norm(_query).toLowerCase();
    var list = q.isEmpty
        ? List<College>.of(_visible)
        : _visible.where((c) {
            return _searchText(c).contains(q) ||
                c.building.toString() == q ||
                _placeHits(c).isNotEmpty;
          }).toList();

    switch (_sort) {
      case _Sort.name:
        list.sort((a, b) => _nameAr(a).compareTo(_nameAr(b)));
        break;
      case _Sort.normal:
        break;
    }
    return list;
  }

  void _openCollege(College c) {
    // تحويل الأرقام العربية لإنجليزية وإزالة المسافات الزايدة
    final name = c.nameAr
        .replaceAll('٢', '2')
        .replaceAll('١', '1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    debugPrint('Tapped college: "$name" (building ${c.building})');

    Widget? page;
    if (name == 'كلية تكنولوجيا المعلومات') {
      page = const ItCollegeDetailsPage();
    } else if (name == 'كلية الهندسة') {
      page = const EngineeringCollegeDetailsPage();
    } else if (name.contains('الرياضة') || name.contains('الرياضه')) {
      // كلية علوم الرياضة (لازم يكون قبل شرط التربية)
      page = const SportCollegeDetailsPage();
    } else if (name.contains('الأعمال') || name.contains('الاعمال')) {
      page = const BusinessCollegeDetailsPage();
    } else if (name.contains('العلوم') && name.contains('2')) {
      page = const ScienceCollege2DetailsPage();
    } else if (name.contains('العلوم') && name.contains('1')) {
      page = const ScienceCollege1DetailsPage();
    } else if (name.contains('الصيدلة') || name.contains('الصيدله')) {
      page = const PharmacyCollegeDetailsPage();
    } else if (name
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .contains('الاسنان')) {
      // لازم يكون قبل شرط الطب
      page = const DentistryCollegeDetailsPage();
    } else if (name.contains('الطب')) {
      page = const MedicineCollegeDetailsPage();
    } else if (name
        .replaceAll('آ', 'ا')
        .replaceAll('أ', 'ا')
        .contains('الاداب')) {
      page = const ArtsCollegeDetailsPage();
    } else if (name.contains('التربية') ||
        name.contains('التربيه') ||
        name.contains('العلوم التربوية') ||
        name.contains('العلوم التربويه')) {
      // كلية العلوم التربوية
      page = const EducationCollegeDetailsPage();
    } else if (_isSharia(c)) {
      // كلية الشريعة والحقوق (كرت واحد)
      page = const ShariaLawCollegeDetailsPage();
    }

    if (page != null) {
      Navigator.push(context, _slowRoute(page));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_nameAr(c)} • مبنى ${c.building}')),
      );
    }
  }

  void _toggleFav(College c) {
    final added = toggleFavorite(c.nameAr);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1300),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          backgroundColor: _isDark ? _aquaFoam : _cyberTeal,
          content: Text(
            added
                ? 'أُضيفت ${_nameAr(c)} للمفضلة'
                : 'أُزيلت ${_nameAr(c)} من المفضلة',
            style: TextStyle(color: _isDark ? _cyberTeal : _aquaFoam),
          ),
        ),
      );
  }

  /// زر المفضلة (قلب). [onImage] = true لما يكون فوق صورة الكلية.
  Widget _favBtn(College c, {required bool onImage}) {
    const heart = Color(0xFFFF4D6D);
    final bg = onImage ? Colors.black.withAlpha(95) : _tileBg;
    final off = onImage ? Colors.white : _title;

    return ValueListenableBuilder<Set<String>>(
      valueListenable: favoritesNotifier,
      builder: (context, favs, _) {
        final on = favs.contains(c.nameAr);
        return Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _toggleFav(c),
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  on ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  key: ValueKey(on),
                  size: 22,
                  color: on ? heart : off,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// ظهور الكرت واحد ورا الثاني: تلاشي + انزلاق من تحت (نفس حركة الفيديو)
  /// الكرت رقم i بيتأخر i × 80ms. الـ key بيعيد تشغيل الحركة لما يتغير
  /// البحث أو الترتيب أو نمط العرض.
  Widget _appear(int i, Widget child) {
    return child
        .animate(
          key: ValueKey('$i$_query${_sort.name}$_grid'),
          delay: (_staggerMs * i.clamp(0, _staggerMaxItems)).ms,
        )
        .fadeIn(duration: 400.ms, curve: Curves.easeOut)
        .slideY(
          begin: 0.2,
          end: 0,
          duration: 400.ms,
          curve: Curves.easeOutCubic,
        );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(context, list.length)),
            SliverToBoxAdapter(child: _buildStats(list.length)),
            SliverToBoxAdapter(child: _buildControls()),
            if (list.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _buildEmpty())
            else if (_grid)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                sliver: SliverGrid(
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    mainAxisExtent: 232,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _appear(i, _gridCard(list[i], i)),
                    childCount: list.length,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                sliver: SliverList.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _appear(i, _listCard(list[i], i)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ====================== الهيدر + البحث ======================
  Widget _buildHeader(BuildContext context, int count) {
    final top = MediaQuery.of(context).padding.top;
    final colors = _isDark
        ? [const Color(0xFF021F26), const Color(0xFF05505F)]
        : [_cyberTeal, const Color(0xFF0A6475)];

    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: colors,
              ),
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(36)),
            ),
            child: Stack(
              children: [
                // معلم الجامعة كعلامة مائية
                Positioned(
                  left: -30,
                  bottom: -26,
                  child: Icon(
                    Icons.account_balance_outlined,
                    size: 190,
                    color: _aquaFoam.withAlpha(20),
                  ),
                ),
                Positioned(
                  right: -50,
                  top: -60,
                  child: _circle(190, _aquaFoam.withAlpha(16)),
                ),
                Positioned(
                  left: 80,
                  top: 30,
                  child: _circle(36, _aquaFoam.withAlpha(22)),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(12, top + 8, 16, 62),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _glassBtn(
                        child: const Icon(Icons.arrow_back_ios_new,
                            color: _aquaFoam, size: 20),
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'الكليات',
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'استكشف كليات جامعة مؤتة',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _aquaFoam.withAlpha(215),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // البحث العائم
          Positioned(
            left: 20,
            right: 20,
            bottom: -26,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: _shadow,
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: TextField(
                controller: _search,
                style: TextStyle(color: _title),
                textDirection: TextDirection.rtl,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'ابحث عن كلية أو قاعة أو مكان...',
                  hintStyle: TextStyle(color: _sub, fontSize: 14),
                  prefixIcon: Icon(Icons.search_rounded, color: _title),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: Icon(Icons.close_rounded, color: _sub),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                  filled: true,
                  fillColor: _surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(color: _title, width: 1.4),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassBtn({required Widget child, required VoidCallback onTap}) {
    return Material(
      color: _aquaFoam.withAlpha(30),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(11), child: child),
      ),
    );
  }

  Widget _circle(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  // ====================== الإحصائيات ======================
  Widget _buildStats(int shown) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
      child: SizedBox(
        height: 112, // ارتفاع ثابت لكل الكروت
        child: Row(
          children: [
            Expanded(
              child: _statTile(
                Icons.school_outlined,
                'كلية',
                animateTo: _visible.length,
              ),
            ),
            const SizedBox(width: 10),
            // كرت المبنى ثابت: نص مباشر بدون أنيميشن
            Expanded(
              child: _statTile(
                Icons.apartment_rounded,
                'مبنى',
                text: '20+',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statTile(
                Icons.filter_list_rounded,
                'نتيجة',
                animateTo: shown,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// إذا [animateTo] موجود الرقم بيعدّ بأنيميشن، وإلا بيعرض [text] ثابت.
  Widget _statTile(
    IconData icon,
    String label, {
    int? animateTo,
    String text = '',
  }) {
    final numberStyle = TextStyle(
      color: _title,
      fontSize: 20,
      fontWeight: FontWeight.w800,
    );

    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: _tileBg, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: _title),
          ),
          const SizedBox(height: 8),
          if (animateTo != null)
            TweenAnimationBuilder<int>(
              key: ValueKey('$label$animateTo'),
              tween: IntTween(begin: 0, end: animateTo),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Text('$v', style: numberStyle),
            )
          else
            Directionality(
              textDirection: TextDirection.ltr, // عشان تظهر 20+ مظبوطة
              child: Text(text, style: numberStyle),
            ),
          Text(label, style: TextStyle(color: _sub, fontSize: 12)),
        ],
      ),
    );
  }

  // ====================== الترتيب + نمط العرض ======================
  Widget _buildControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('الكل', _Sort.normal, Icons.apps_rounded),
                  const SizedBox(width: 8),
                  _chip('أبجدي', _Sort.name, Icons.sort_by_alpha_rounded),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                _viewBtn(Icons.grid_view_rounded, true),
                _viewBtn(Icons.view_agenda_outlined, false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, _Sort s, IconData icon) {
    final on = _sort == s;
    final fg = on ? (_isDark ? _cyberTeal : _aquaFoam) : _title;
    return GestureDetector(
      onTap: () => setState(() => _sort = s),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: on ? (_isDark ? _aquaFoam : _cyberTeal) : _surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: on ? Colors.transparent : _border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _viewBtn(IconData icon, bool gridMode) {
    final on = _grid == gridMode;
    return GestureDetector(
      onTap: () => setState(() => _grid = gridMode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: on ? _tileBg : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: on ? _title : _sub),
      ),
    );
  }

  // ====================== الجزء المرئي (صورة / تدرج) ======================
  Widget _visual(College c, int i, {required double iconSize}) {
    final g = _grads[i % _grads.length];
    final photo = c.imagePath ?? _photos[c.nameAr];

    return Stack(
      fit: StackFit.expand,
      children: [
        if (photo != null)
          Image.asset(
            photo,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _gradBox(g),
          )
        else
          _gradBox(g),
        // طبقة تعتيم خفيفة لتوضيح الأيقونة فوق الصورة
        if (photo != null)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withAlpha(90)],
              ),
            ),
          ),
        if (photo == null) ...[
          Positioned(
            left: -iconSize * 0.25,
            bottom: -iconSize * 0.3,
            child: Icon(
              c.icon,
              size: iconSize * 2.2,
              color: _aquaFoam.withAlpha(30),
            ),
          ),
          Positioned(
            right: -14,
            top: -14,
            child: _circle(60, _aquaFoam.withAlpha(20)),
          ),
        ],
        Center(
          child: Container(
            width: iconSize + 22,
            height: iconSize + 22,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(photo == null ? 28 : 60),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withAlpha(90), width: 1.2),
            ),
            child: Icon(c.icon, size: iconSize, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _gradBox(List<Color> g) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: g,
          ),
        ),
      );

  // ====================== نص أسفل الكرت (تصفح / المكان المطابق) ======================
  /// لما يكون في بحث وفي مكان مطابق جوا الكلية، بيظهر اسم المكان والطابق
  /// بدل "تصفح تفاصيل الكلية". وإذا في أكثر من مكان بيظهر (+N).
  Widget _cardHint(College c, {required double fontSize, int maxLines = 1}) {
    final hits = _placeHits(c);

    if (hits.isEmpty) {
      return Text(
        'تصفح تفاصيل الكلية',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: _title,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    final first = hits.first;
    final more = hits.length > 1 ? '  (+${hits.length - 1})' : '';

    return Row(
      children: [
        Icon(Icons.place_rounded, size: fontSize + 2, color: _title),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            '${first.text} • ${first.floor}$more',
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _title,
              fontSize: fontSize,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  // ====================== كرت الشبكة ======================
  Widget _gridCard(College c, int i) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(color: _shadow, blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Material(
        color: _surface,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openCollege(c),
          child: Column(
            children: [
              SizedBox(
                height: 108,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _visual(c, i, iconSize: 28),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: _favBtn(c, onImage: true),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _nameAr(c),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _title,
                          fontSize: 14.5,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            _nameEn(c),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: _sub, fontSize: 11),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: _cardHint(c, fontSize: 12, maxLines: 2),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: _tileBg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.arrow_back_rounded,
                                size: 16, color: _title),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ====================== كرت القائمة ======================
  Widget _listCard(College c, int i) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: _shadow, blurRadius: 14, offset: const Offset(0, 5)),
        ],
      ),
      child: Material(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openCollege(c),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: 92,
                    height: 92,
                    child: _visual(c, i, iconSize: 26),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _nameAr(c),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _title,
                          fontSize: 16,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          _nameEn(c),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _sub, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _cardHint(c, fontSize: 12.5, maxLines: 2),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 92,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _favBtn(c, onImage: false),
                      Icon(Icons.chevron_left_rounded, color: _sub),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ====================== لا نتائج ======================
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 64, color: _sub),
          const SizedBox(height: 12),
          Text(
            'ما لقينا كلية أو مكان بهالاسم',
            style: TextStyle(
              color: _title,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'جرّب كلمة ثانية أو رقم القاعة',
            style: TextStyle(color: _sub, fontSize: 13),
          ),
        ],
      ),
    );
  }
}