import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'campus_map_screen.dart'; // خريطة الكامبس للتاب
import 'colleges_screen.dart';
import 'favourite_screen.dart';
import 'account_screen.dart';
import 'start_navigation_screen.dart';
import 'nav_ai_screen.dart';
import 'other_places_screen.dart';
import 'schedule_data.dart';
import 'schedule_screen.dart';
import 'next_card.dart';
import 'weather.dart';
import 'calendar_screen.dart';

// ╔═══════════════════════════════════════════════╗
// ║  اختار الباليت من هون:                        ║
// ║  0 = Cyber Teal + Aqua Foam (الأصلية)         ║
// ║  1 = Inkberry + Peach                         ║
// ║  2 = Blueberry + Cream Soda                   ║
// ║  3 = Quantum Blue + Ice Glass                 ║
// ║  4 = Zero Black + Ghost Green (الجديدة)       ║
// ╚═══════════════════════════════════════════════╝
const int kPalette = 0;

// Inkberry #1A0B2E | Peach #FFB7A5
// Blueberry #253B90 | Cream Soda #FEEFC8
// Quantum Blue #2950F6 | Ice Glass #DFF8FD
// Zero Black #050505 | Ghost Green #D7FFE0
const Color cyberTeal = kPalette == 4
    ? Color(0xFF050505)
    : kPalette == 3
        ? Color(0xFF2950F6)
        : kPalette == 2
            ? Color(0xFF253B90)
            : kPalette == 1
                ? Color(0xFF1A0B2E)
                : Color(0xFF03303B);
const Color aquaFoam = kPalette == 4
    ? Color(0xFFD7FFE0)
    : kPalette == 3
        ? Color(0xFFDFF8FD)
        : kPalette == 2
            ? Color(0xFFFEEFC8)
            : kPalette == 1
                ? Color(0xFFFFB7A5)
                : Color(0xFF96FCDF);

/// الثيمات اللي بنبدّل بينها بتأثير الدائرة (استخدمهم بـ main.dart كمان)
final ThemeData appLightTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: cyberTeal,
    brightness: Brightness.light,
  ),
);

final ThemeData appDarkTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: cyberTeal,
    brightness: Brightness.dark,
  ),
);

/// بنخليه محدّث عشان أي شاشة ثانية بتسمع له تضل متزامنة
final ValueNotifier<ThemeMode> themeNotifier =
    ValueNotifier(ThemeMode.light);

/// لوحة الألوان
class _Pal {
  final bool dark;
  const _Pal(this.dark);

  // teal / ink / blueberry / quantum / zero
  static Color _pick(
    Color teal,
    Color ink,
    Color blue,
    Color quantum,
    Color zero,
  ) =>
      kPalette == 4
          ? zero
          : kPalette == 3
              ? quantum
              : kPalette == 2
                  ? blue
                  : (kPalette == 1 ? ink : teal);

  Color get bg => dark
      ? _pick(
          const Color(0xFF01181E),
          const Color(0xFF0F0719),
          const Color(0xFF0B1230),
          const Color(0xFF060B24),
          const Color(0xFF030303),
        )
      : _pick(
          const Color(0xFFF2FFFB),
          const Color(0xFFFFF6F3),
          const Color(0xFFFFF9EA),
          const Color(0xFFF3FCFF),
          const Color(0xFFF4FFF6),
        );
  Color get surface => dark
      ? _pick(
          const Color(0xFF042A33),
          const Color(0xFF241240),
          const Color(0xFF142048),
          const Color(0xFF0E1740),
          const Color(0xFF101412),
        )
      : Colors.white;
  Color get actionBg => dark
      ? _pick(
          const Color(0xFF053844),
          const Color(0xFF2E1850),
          const Color(0xFF1B2A5E),
          const Color(0xFF142158),
          const Color(0xFF1A221C),
        )
      : _pick(
          const Color(0xFFE3FBF4),
          const Color(0xFFFFE7E0),
          const Color(0xFFFFF0CC),
          const Color(0xFFE4F7FD),
          const Color(0xFFE3FFE9),
        );
  Color get border => dark
      ? _pick(
          const Color(0xFF0B5566),
          const Color(0xFF45266E),
          const Color(0xFF2C3F85),
          const Color(0xFF22379A),
          const Color(0xFF2A352D),
        )
      : _pick(
          const Color(0xFFCFF7EA),
          const Color(0xFFFFD3C7),
          const Color(0xFFF5E1AA),
          const Color(0xFFC4EBF7),
          const Color(0xFFC5F2CE),
        );

  Color get title => dark ? aquaFoam : cyberTeal;
  Color get sub => dark
      ? aquaFoam.withAlpha(170)
      : _pick(
          const Color(0xFF2A7F85),
          const Color(0xFF7A5A8C),
          const Color(0xFF5B6BA8),
          const Color(0xFF5772C9),
          const Color(0xFF4F7A5C),
        );

  Color get bar => dark
      ? _pick(
          const Color(0xFF021F26),
          const Color(0xFF120824),
          const Color(0xFF0E1740),
          const Color(0xFF0A1236),
          const Color(0xFF000000),
        )
      : cyberTeal;
  Color get snackBg => dark ? aquaFoam : cyberTeal;
  Color get snackFg => dark ? cyberTeal : aquaFoam;
}

class HomePageScreen extends StatefulWidget {
  const HomePageScreen({super.key});

  @override
  State<HomePageScreen> createState() => _HomePageScreenState();
}

class _HomePageScreenState extends State<HomePageScreen> {
  int selectedIndex = 0;

  /// بعد أول فتح لـ NAV AI بنخلي الشاشة محفوظة عشان ما تضيع المحادثة
  bool _aiOpened = false;

  /// نفس الفكرة للخريطة
  bool _mapOpened = false;

  final GlobalKey<CurvedNavigationBarState> _navKey = GlobalKey();

  // 0 الرئيسية | 1 الخريطة | 2 NAV AI (بالمنتصف) | 3 المفضلة | 4 حسابي
  static const List<_NavItem> _navItems = [
    _NavItem(Icons.home_rounded, 'الرئيسية'),
    _NavItem(Icons.map_rounded, 'الخريطة'),
    _NavItem(Icons.auto_awesome, 'NAV AI'),
    _NavItem(Icons.star_rounded, 'المفضلة'),
    _NavItem(Icons.person_rounded, 'حسابي'),
  ];

  @override
  void initState() {
    super.initState();
    ScheduleStore.load(); // تحميل جدول المحاضرات المحفوظ
  }

  bool get isDark => Theme.of(context).brightness == Brightness.dark;

  /// تبديل الثيم بتأثير الدائرة (زي Telegram) — الدائرة بتبدأ من مكان الزر
  /// [switcherContext] لازم يكون من builder تاع ThemeSwitcher
  void toggleTheme(BuildContext switcherContext) {
    final goingDark = !isDark;

    ThemeSwitcher.of(switcherContext).changeTheme(
      theme: goingDark ? appDarkTheme : appLightTheme,
      isReversed: !goingDark, // الدائرة بتنكمش عند الرجوع للفاتح
    );

    themeNotifier.value = goingDark ? ThemeMode.dark : ThemeMode.light;
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: _Pal(isDark).snackFg),
        ),
        backgroundColor: _Pal(isDark).snackBg,
      ),
    );
  }

  void openCalendar() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CalendarScreen()),
    );
  }

  void openNavigation() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StartNavigationScreen()),
    );
  }

  void openOtherPlaces() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OtherPlacesScreen()),
    );
  }

  void openColleges() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CollegesScreen()),
    );
  }

  void openSchedule() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScheduleScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _Pal(isDark);

    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: p.bar,
      systemNavigationBarIconBrightness: Brightness.light,
    );

    final scaffold = Scaffold(
      backgroundColor: p.bg,
      body: IndexedStack(
        // children: 0 رئيسية | 1 مفضلة | 2 حسابي | 3 NAV AI | 4 الخريطة
        index: const {0: 0, 3: 1, 4: 2, 2: 3, 1: 4}[selectedIndex] ?? 0,
        sizing: StackFit.expand,
        children: [
          _buildHome(p),
          selectedIndex == 3
              ? const FavoritesScreen(embedded: true)
              : const SizedBox.shrink(),
          selectedIndex == 4
              ? AccountScreen(
                  embedded: true,
                  onOpenFavorites: () => _goToTab(3),
                )
              : const SizedBox.shrink(),
          _aiOpened
              ? const NavAiScreen(embedded: true)
              : const SizedBox.shrink(),
          _mapOpened
              ? const CampusMapScreen(embedded: true)
              : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _buildNavBar(p.bg),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: Directionality(
        textDirection: TextDirection.rtl,
        // المنطقة اللي بتنعمل عليها لقطة شاشة وبتظهر فيها دائرة التبديل
        child: ThemeSwitchingArea(child: scaffold),
      ),
    );
  }

  // ───────────────────────── الصفحة الرئيسية ─────────────────────────

  Widget _buildHome(_Pal p) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          _buildHeader(p),
          const SizedBox(height: 16),
          _buildHero(),
          const SizedBox(height: 14),
          Row(
            children: [
              _shortcut(p, Icons.apartment_rounded, 'الكليات', openColleges),
              const SizedBox(width: 10),
              _shortcut(
                  p, Icons.place_rounded, 'أماكن أخرى', openOtherPlaces),
              const SizedBox(width: 10),
              _shortcut(
                  p, Icons.event_note_rounded, 'التقويم', openCalendar),
            ],
          ),
          const SizedBox(height: 20),
          NextLectureCard(onOpenSchedule: openSchedule),
          const SizedBox(height: 24),
          Text(
            'Mutah University',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: p.sub,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(_Pal p) {
    return Row(
      children: [
        Image.asset('image/app_logo.png', width: 52, height: 52),
        const SizedBox(width: 12),
        Expanded(
          // FittedBox عشان العنوان يصغّر شوي على الشاشات الضيقة وما يصير overflow
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mutah-Nav',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: p.title,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Your Campus, Your Way',
                  style: TextStyle(color: p.sub, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
        const WeatherBadge(), // الطقس
        const SizedBox(width: 8),
        // زر الثيم: ThemeSwitcher بيحدد نقطة بداية الدائرة من مكان الزر
        ThemeSwitcher(
          builder: (switcherContext) => _roundIconButton(
            p,
            tooltip: isDark ? 'الوضع الفاتح' : 'الوضع الداكن',
            onPressed: () => toggleTheme(switcherContext),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              transitionBuilder: (child, anim) =>
                  RotationTransition(turns: anim, child: child),
              child: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                key: ValueKey(isDark),
                color: p.title,
                size: 22,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _roundIconButton(
          p,
          tooltip: 'الإشعارات',
          onPressed: () => showMessage('لا توجد إشعارات جديدة'),
          child: Icon(Icons.notifications_none_rounded,
              color: p.title, size: 22),
        ),
      ],
    );
  }

  Widget _roundIconButton(
    _Pal p, {
    required String tooltip,
    required VoidCallback onPressed,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.surface,
        shape: CircleBorder(side: BorderSide(color: p.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(width: 42, height: 42, child: Center(child: child)),
        ),
      ),
    );
  }

  /// صورة الجامعة + الترحيب + زر "ابدأ الملاحة" بكرت واحد
  Widget _buildHero() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: cyberTeal,
              child: Image.asset(
                'image/MUU.jpeg',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [cyberTeal.withAlpha(150), cyberTeal.withAlpha(240)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'مرحباً بعودتك 👋',
                  style: TextStyle(
                    color: aquaFoam,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'وين حاب تروح اليوم؟',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
                const SizedBox(height: 34),
                Material(
                  color: aquaFoam,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: openNavigation,
                    child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          Icon(Icons.near_me_rounded, color: cyberTeal),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'ابدأ الملاحة',
                              style: TextStyle(
                                color: cyberTeal,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.west_rounded,
                            textDirection: TextDirection.ltr,
                            color: cyberTeal,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shortcut(_Pal p, IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.actionBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: p.title, size: 22),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      color: p.title,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ───────────────────────── الشريط السفلي (بدون تغيير بالوظيفة) ─────────────────────────

  Widget _buildNavBar(Color pageBg) {
    final int last = _navItems.length - 1;
    final Color barColor = _Pal(isDark).bar;

    final visualItems = List<Widget>.generate(_navItems.length, (v) {
      final logical = last - v;
      final item = _navItems[logical];
      final selected = logical == selectedIndex;

      if (selected) {
        return Icon(item.icon, size: 28, color: cyberTeal);
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(item.icon, size: 26, color: aquaFoam),
          const SizedBox(height: 2),
          Text(
            item.label,
            style: TextStyle(
              fontSize: 10.5,
              color: aquaFoam.withAlpha(220),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    });

    return Directionality(
      textDirection: TextDirection.ltr,
      child: CurvedNavigationBar(
        key: _navKey,
        index: last - selectedIndex,
        height: 68,
        items: visualItems,
        color: barColor,
        buttonBackgroundColor: aquaFoam,
        backgroundColor: pageBg,
        animationCurve: Curves.easeInOut,
        animationDuration: const Duration(milliseconds: 500),
        letIndexChange: _letIndexChange,
        onTap: _onNavTap,
      ),
    );
  }

  bool _letIndexChange(int index) => true;

  void _onNavTap(int visualIndex) {
    final int logical = (_navItems.length - 1) - visualIndex;

    setState(() {
      selectedIndex = logical;
      if (logical == 2) _aiOpened = true;
      if (logical == 1) _mapOpened = true;
    });
  }

  void _goToTab(int logical) {
    _navKey.currentState?.setPage((_navItems.length - 1) - logical);
  }
}

class _NavItem {
  final IconData icon;
  final String label;

  const _NavItem(this.icon, this.label);
}