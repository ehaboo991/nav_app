import 'dart:async';

import 'package:flutter/material.dart';

import 'app_navigator.dart';
import 'app_pallete.dart';
import 'home_page_screens.dart' show cyberTeal, aquaFoam;
import 'schedule_data.dart';
import 'user_location.dart';

const List<String> _months = [
  'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
  'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
];

/// كرت "محاضرتك الجاية" الصغير + جدول المحاضرات لكل يوم
class NextLectureCard extends StatefulWidget {
  final VoidCallback onOpenSchedule;

  const NextLectureCard({super.key, required this.onOpenSchedule});

  @override
  State<NextLectureCard> createState() => _NextLectureCardState();
}

class _NextLectureCardState extends State<NextLectureCard> {
  static const Color _urgent = Color(0xFFFFC857);

  Timer? _timer;
  late final PageController _pages;
  late int _page;

  @override
  void initState() {
    super.initState();
    // بنفتح على اليوم، وإذا جمعة أو سبت على الأحد
    final i = kStudyDays.indexOf(DateTime.now().weekday);
    _page = i < 0 ? 0 : i;
    _pages = PageController(initialPage: _page);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// تاريخ اليوم [weekday] ضمن أسبوع الدوام الحالي (أو الجاي إذا عطلة)
  DateTime _dateOf(int weekday, DateTime now) {
    final weekend = !kStudyDays.contains(now.weekday);
    final shift = weekend ? 7 - now.weekday % 7 : -(now.weekday % 7);
    return DateTime(now.year, now.month, now.day + shift + weekday % 7);
  }

  double get _scale =>
      (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0);

  @override
  Widget build(BuildContext context) {
    final p = AppPal.of(context);

    return ValueListenableBuilder<List<Lecture>>(
      valueListenable: ScheduleStore.lectures,
      builder: (context, all, _) => ValueListenableBuilder<Offset?>(
        valueListenable: userLocationNotifier,
        builder: (context, loc, _) {
          final now = DateTime.now();
          final next = findNextLecture(all, now);
          if (next == null) return _empty(p);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _nextCard(p, next, now, loc),
              const SizedBox(height: 18),
              _week(p, next, now),
            ],
          );
        },
      ),
    );
  }

  // ───────────── كرت المحاضرة الجاية ─────────────

  (String, bool) _status(NextLecture n, DateTime now, Offset? loc) {
    final l = n.lecture;
    if (n.ongoing) {
      final left = l.endMin - (now.hour * 60 + now.minute);
      return ('جارية الآن • بتخلص بعد ${fmtDuration(left)}', false);
    }
    if (n.dayOffset == 1) return ('محاضرتك الجاية • بكرة', false);
    if (n.dayOffset > 1) {
      return ('محاضرتك الجاية • ${kDayNames[n.start.weekday]}', false);
    }
    final toStart = n.start.difference(now).inMinutes;
    final walk = Walk.toBuilding(loc, l.building) ?? Walk.defaultMinutes;
    if (toStart <= walk) return ('اطلع الآن! المشي ~$walk د', true);
    return ('اطلع بعد ${fmtDuration(toStart - walk)} • المشي ~$walk د', false);
  }

  Widget _nextCard(AppPal p, NextLecture n, DateTime now, Offset? loc) {
    final l = n.lecture;
    final (text, urgent) = _status(n, now, loc);
    final soft = aquaFoam.withAlpha(180);

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [cyberTeal, p.deep],
          ),
          border: Border.all(color: aquaFoam.withAlpha(p.dark ? 55 : 28)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          // بدل زر "وصّلني": الضغط على الكرت بيوصّلك
          onTap: () => navigateToLecture(l),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: urgent ? _urgent : aquaFoam,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: cyberTeal,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.course,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            l.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: soft, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          fmtTime(l.startMin),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'حتى ${fmtTime(l.endMin)}',
                          style: TextStyle(color: soft, fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ───────────── كرت جدول المحاضرات (تصميم الصورة) ─────────────

  Widget _week(AppPal p, NextLecture next, DateTime now) {
    final s = _scale;
    final count = ScheduleStore.forDay(kStudyDays[_page]).length;
    final rows = count == 0 ? 1 : count;
    // البانر + الصفوف
    final height = 62 * s + 4 + rows * (66 * s + 8);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(p.dark ? 40 : 15),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              _header(p),
              const SizedBox(height: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                height: height,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: kStudyDays.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => _dayPage(p, kStudyDays[i], next, now),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < kStudyDays.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 21 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page ? p.primaryBg : p.border,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // أول عنصر بالـ Row بيكون على اليمين (RTL)
  Widget _header(AppPal p) {
    return Row(
      children: [
        TextButton(
          onPressed: widget.onOpenSchedule,
          style: TextButton.styleFrom(
            foregroundColor: p.title,
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // textDirection: ltr عشان السهم ما ينقلب
              Icon(Icons.chevron_right_rounded,
                  size: 20, textDirection: TextDirection.ltr),
              SizedBox(width: 3),
              Text('عرض الكل', style: TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'جدول المحاضرات',
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.title,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Icon(Icons.calendar_month_rounded, color: p.title, size: 27),
      ],
    );
  }

  // ───────────── صفحة اليوم ─────────────

  Widget _dayPage(AppPal p, int day, NextLecture next, DateTime now) {
    final s = _scale;
    final list = ScheduleStore.forDay(day);
    final date = _dateOf(day, now);
    final upcoming = list
        .where((l) => date.add(Duration(minutes: l.endMin)).isAfter(now))
        .length;

    return Column(
      children: [
        Container(
          height: 62 * s,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: p.actionBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 21, color: p.title),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kDayNames[day]!,
                    style: TextStyle(color: p.sub, fontSize: 12),
                  ),
                  Text(
                    '${date.day} ${_months[date.month - 1]}',
                    style: TextStyle(
                      color: p.title,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  upcoming > 0 ? 'المحاضرات القادمة' : 'المحاضرات',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.title, fontSize: 13),
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(
                radius: 17,
                backgroundColor: p.surface,
                child: Text(
                  '${upcoming > 0 ? upcoming : list.length}',
                  style: TextStyle(
                    color: p.title,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (list.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'ما عندك محاضرات بهذا اليوم',
                style: TextStyle(
                  color: p.sub,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          )
        else
          for (var i = 0; i < list.length; i++)
            _row(
              p,
              list[i],
              date,
              next,
              now,
              first: i == 0,
              last: i == list.length - 1,
            ),
      ],
    );
  }

  // ───────────── صف المحاضرة ─────────────

  Widget _row(
    AppPal p,
    Lecture l,
    DateTime date,
    NextLecture next,
    DateTime now, {
    required bool first,
    required bool last,
  }) {
    final s = _scale;
    final done = !date.add(Duration(minutes: l.endMin)).isAfter(now);
    final isNext =
        next.lecture.id == l.id && DateUtils.isSameDay(next.start, date);
    final main = done ? p.sub : p.title;
    final line = p.primaryBg.withAlpha(150);

    return SizedBox(
      height: 66 * s + 8,
      child: Stack(
        children: [
          // خلفية الصف (الضغط عليها بيوصّلك للمحاضرة)
          Positioned.fill(
            top: 4,
            bottom: 4,
            child: Material(
              color: p.actionBg.withAlpha(p.dark ? 100 : 80),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: isNext
                    ? BorderSide(color: p.primaryBg.withAlpha(120))
                    : BorderSide.none,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => navigateToLecture(l),
              ),
            ),
          ),
          // المحتوى بطول الصف كامل عشان الخط يضل متصل بين الصفوف
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Icon(Icons.schedule_rounded, size: 17, color: main),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 58 * s,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fmtTime(l.startMin),
                            maxLines: 1,
                            style: TextStyle(
                              color: main,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            fmtTime(l.endMin),
                            maxLines: 1,
                            style: TextStyle(color: p.sub, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 18,
                      child: Column(
                        children: [
                          Expanded(
                            child: Container(
                              width: 2,
                              color: first ? Colors.transparent : line,
                            ),
                          ),
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: done ? p.border : p.primaryBg,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              width: 2,
                              color: last ? Colors.transparent : line,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.course,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: main,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            done ? '${l.place} • انتهت' : l.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: p.sub, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_left_rounded,
                        color: main, textDirection: TextDirection.ltr),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────── لما يكون الجدول فاضي ─────────────

  Widget _empty(AppPal p) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(Icons.calendar_month_rounded, color: p.title),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'أضف جدولك الدراسي',
              style: TextStyle(color: p.title, fontWeight: FontWeight.w800),
            ),
          ),
          FilledButton(
            onPressed: widget.onOpenSchedule,
            style: FilledButton.styleFrom(
              backgroundColor: p.primaryBg,
              foregroundColor: p.onPrimary,
            ),
            child: const Text('أضف'),
          ),
        ],
      ),
    );
  }
}