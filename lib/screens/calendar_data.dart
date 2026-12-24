// المصدر: التقويم الجامعي - وحدة القبول والتسجيل، جامعة مؤتة (31/08/2026) - الفصل الثاني

enum EventType { study, registration, exam, holiday, deadline, results }

class CalendarEvent {
  final String title;
  final DateTime start;
  final DateTime end;
  final EventType type;

  CalendarEvent(this.type, this.title, int y, int m, int d,
      [int? endY, int? endM, int? endD])
      : start = DateTime(y, m, d),
        end = DateTime(endY ?? y, endM ?? m, endD ?? d);
}

class Semester {
  final String name;
  final List<CalendarEvent> events; // مرتبة حسب تاريخ البداية

  final DateTime firstWeek; // أحد الأسبوع الأول
  final int weeks;

  const Semester(this.name, this.events,
      {required this.firstWeek, required this.weeks});
}

const _s = EventType.study;
const _r = EventType.registration;
const _e = EventType.exam;
const _h = EventType.holiday;
const _d = EventType.deadline;
const _res = EventType.results;

/// لإضافة الفصل الثاني أو الصيفي: ضيف Semester جديد هون
final List<Semester> semesters = [
  Semester('الفصل الثاني 2026/2027', [
    CalendarEvent(_r, 'فترة السحب والإضافة لجميع الطلبة', 2027, 2, 14, 2027, 2, 16),
    CalendarEvent(_s, 'بدء دوام أعضاء هيئة التدريس', 2027, 2, 14),
    CalendarEvent(_s, 'بدء التدريس للفصل الدراسي الثاني', 2027, 2, 21),
    CalendarEvent(_e, 'آخر موعد لعقد امتحان غير المكتمل', 2027, 2, 25),
    CalendarEvent(_res, 'آخر موعد لتزويد وحدة القبول والتسجيل بنتائج امتحان غير المكتمل من الكليات', 2027, 3, 4),
    CalendarEvent(_h, 'عيد الفطر السعيد (تقديراً)', 2027, 3, 9, 2027, 3, 11),
    CalendarEvent(_d, 'آخر موعد لتقديم طلبات تأجيل الدراسة', 2027, 4, 1),
    CalendarEvent(_e, 'آخر موعد لعقد الاختبار الأول', 2027, 4, 1),
    CalendarEvent(_e, 'امتحانات منتصف الفصل', 2027, 4, 11, 2027, 4, 22),
    CalendarEvent(_h, 'عيد العمال', 2027, 5, 1),
    CalendarEvent(_e, 'آخر موعد لعقد الاختبار الثاني', 2027, 5, 13),
    CalendarEvent(_h, 'وقفة عرفة (تقديراً)', 2027, 5, 15),
    CalendarEvent(_h, 'عيد الأضحى المبارك (تقديراً)', 2027, 5, 16, 2027, 5, 19),
    CalendarEvent(_d, 'انتهاء فترة الانسحاب من دراسة مادة أو أكثر', 2027, 5, 20),
    CalendarEvent(_d, 'آخر موعد لمناقشة الرسائل الجامعية', 2027, 5, 20),
    CalendarEvent(_e, 'الامتحانات النهائية للمواد المحوسبة', 2027, 5, 22, 2027, 6, 3),
    CalendarEvent(_h, 'عيد الاستقلال', 2027, 5, 25),
    CalendarEvent(_e, 'الامتحانات النهائية للفصل الدراسي الثاني', 2027, 5, 29, 2027, 6, 10),
    CalendarEvent(_s, 'آخر يوم للتدريس في الفصل الثاني', 2027, 6, 3),
    CalendarEvent(_h, 'رأس السنة الهجرية 1449 (تقديراً)', 2027, 6, 6),
    CalendarEvent(_res, 'آخر موعد لتسليم النتائج النهائية من الكليات لوحدة القبول والتسجيل', 2027, 6, 13),
    CalendarEvent(_res, 'إقرار مجالس الأقسام لنتائج الطلبة الخريجين', 2027, 6, 15),
    CalendarEvent(_res, 'إقرار مجالس الكليات لنتائج الطلبة الخريجين', 2027, 6, 16),
    CalendarEvent(_d, 'آخر موعد لتقديم طلب مراجعة العلامة النهائية', 2027, 6, 17),
    CalendarEvent(_h, 'بدء إجازة أعضاء هيئة التدريس وعطلة ما بين الفصلين', 2027, 6, 20),
    CalendarEvent(_res, 'توقع إقرار نتائج الطلبة الخريجين من مجلس العمداء', 2027, 6, 22),
    CalendarEvent(_res, 'آخر موعد لتسليم نماذج مراجعة العلامات من الكليات لوحدة القبول والتسجيل', 2027, 6, 24),
  ], firstWeek: DateTime(2027, 2, 21), weeks: 16),
];