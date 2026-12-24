import 'package:flutter/material.dart';

import 'app_pallete.dart';
import 'calendar_data.dart';

const _months = [
  'كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
  'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول',
];

const Map<EventType, (String, IconData, Color)> _types = {
  EventType.study: ('دوام', Icons.school_rounded, Color(0xFF14A38B)),
  EventType.registration: ('تسجيل', Icons.edit_note_rounded, Color(0xFF3D7BE0)),
  EventType.exam: ('امتحانات', Icons.assignment_rounded, Color(0xFFE08A1E)),
  EventType.holiday: ('عطلة', Icons.beach_access_rounded, Color(0xFF8E5BD0)),
  EventType.deadline: ('آخر موعد', Icons.timer_rounded, Color(0xFFD9534F)),
  EventType.results: ('نتائج', Icons.fact_check_rounded, Color(0xFF6B8288)),
};

String _date(DateTime d) => '${d.day} ${_months[d.month - 1]}';

String _range(CalendarEvent e) =>
    e.start == e.end ? _date(e.start) : '${_date(e.start)} - ${_date(e.end)}';

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late int _semester;

  @override
  void initState() {
    super.initState();
    // أول فصل لسا ما خلص، وإذا كلهم خلصوا فآخر واحد
    final today = DateUtils.dateOnly(DateTime.now());
    final i = semesters
        .indexWhere((s) => s.events.any((e) => !e.end.isBefore(today)));
    _semester = i < 0 ? semesters.length - 1 : i;
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPal.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final events = semesters[_semester].events;
    final upcoming = events.where((e) => !e.end.isBefore(today)).toList();
    final semester = semesters[_semester];
    final sinceStart = _daysBetween(semester.firstWeek, today);
    final week = sinceStart ~/ 7 + 1;
    final showWeek = sinceStart >= 0 && week <= semester.weeks;

    final children = <Widget>[
      if (semesters.length > 1) ...[
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < semesters.length; i++)
              ChoiceChip(
                label: Text(semesters[i].name),
                selected: i == _semester,
                onSelected: (_) => setState(() => _semester = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (showWeek)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'الأسبوع $week من ${semester.weeks}',
            style: TextStyle(
                color: p.title, fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ),
      if (upcoming.isNotEmpty) _nextCard(p, upcoming.first, today),
    ];

    DateTime? month;
    for (final e in events) {
      if (month?.month != e.start.month || month?.year != e.start.year) {
        month = e.start;
        children.add(Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(
            '${_months[month.month - 1]} ${month.year}',
            style: TextStyle(
                color: p.title, fontSize: 16, fontWeight: FontWeight.w900),
          ),
        ));
      }
      children.add(_tile(p, e, e.end.isBefore(today)));
    }

    children.add(Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        'على الطالب المنتقل من جامعة أخرى وطالب التجسير تقديم طلب معادلة المواد إلى الكلية المعنية '
        'خلال أول فصلين دراسيين من التحاقه.\n\n'
        'ستعلن الجامعة عن أي عطل إضافية أو تعديل على عطل الأعياد الدينية.',
        textAlign: TextAlign.center,
        style: TextStyle(color: p.sub, fontSize: 11.5),
      ),
    ));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('التقويم الجامعي')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _nextCard(AppPal p, CalendarEvent e, DateTime today) {
    final days = _daysBetween(today, e.start);
    final String when;
    if (days < 0) {
      when = 'جارية الآن';
    } else if (days == 0) {
      when = 'اليوم';
    } else if (days == 1) {
      when = 'بكرة';
    } else {
      when = 'باقي $days ${days == 2 ? 'يومين' : days <= 10 ? 'أيام' : 'يوم'}'
          .replaceFirst('2 يومين', 'يومين');
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.actionBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('الحدث الجاي • $when',
              style: TextStyle(color: p.sub, fontSize: 12.5)),
          const SizedBox(height: 6),
          Text(
            e.title,
            style: TextStyle(
                color: p.title, fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(_range(e), style: TextStyle(color: p.title, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _tile(AppPal p, CalendarEvent e, bool done) {
    final (label, icon, color) = _types[e.type]!;

    return Opacity(
      opacity: done ? .5 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withAlpha(35),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    e.title,
                    style: TextStyle(
                        color: p.title,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text('${_range(e)} • $label',
                      style: TextStyle(color: p.sub, fontSize: 11.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}