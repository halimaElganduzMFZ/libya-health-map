import 'doctor_schedule.dart';

// Transcribed from user-supplied clinic posters. Undated weekly entries
// are references, not confirmed appointments or a guarantee of attendance.
const _weekly = <int, List<(String, int, ShiftPeriod, int)>>{
  DateTime.saturday: [
    ('أ.د. ياسين أبوشحمة', 1, ShiftPeriod.morning, 570),
    ('د. أحمد سويسي', 2, ShiftPeriod.morning, 570),
    ('أ.د. محمد سويسي', 1, ShiftPeriod.evening, 900),
    ('د. أبوبكر طرينة', 2, ShiftPeriod.evening, 930),
    ('د. نسرين المصراتي', 3, ShiftPeriod.evening, 960),
    ('د. أحمد سويسي', 1, ShiftPeriod.night, 1200),
  ],
  DateTime.sunday: [
    ('أ.د. ياسين أبوشحمة', 1, ShiftPeriod.morning, 570),
    ('د. امحمد الرمالي', 2, ShiftPeriod.morning, 570),
    ('أ.د. محمد سويسي', 1, ShiftPeriod.evening, 900),
    ('د. محمد أبوشحمة', 2, ShiftPeriod.evening, 930),
    ('د. امحمد الرمالي', 3, ShiftPeriod.evening, 960),
    ('د. امحمد الرمالي', 1, ShiftPeriod.night, 1200),
  ],
  DateTime.monday: [
    ('د. فاطمة أبوشعالة', 1, ShiftPeriod.morning, 570),
    ('د. أحمد سويسي', 2, ShiftPeriod.morning, 570),
    ('د. أبوبكر طرينة', 1, ShiftPeriod.evening, 930),
    ('د. محمد أبوشحمة', 2, ShiftPeriod.evening, 900),
    ('د. أحمد سويسي', 3, ShiftPeriod.evening, 900),
    ('د. امحمد الرمالي', 1, ShiftPeriod.night, 1200),
  ],
  DateTime.tuesday: [
    ('أ.د. ياسين أبوشحمة', 1, ShiftPeriod.morning, 570),
    ('د. أحمد سويسي', 2, ShiftPeriod.morning, 570),
    ('أ.د. محمد سويسي', 1, ShiftPeriod.evening, 900),
    ('د. أبوبكر طرينة', 2, ShiftPeriod.evening, 930),
    ('د. فاطمة أبوشعالة', 3, ShiftPeriod.evening, 960),
    ('د. أحمد سويسي', 1, ShiftPeriod.night, 1200),
  ],
  DateTime.wednesday: [
    ('د. امحمد الرمالي', 1, ShiftPeriod.morning, 570),
    ('د. أحمد سويسي', 2, ShiftPeriod.morning, 570),
    ('أ.د. محمد سويسي', 1, ShiftPeriod.evening, 900),
    ('أ.د. ياسين أبوشحمة', 2, ShiftPeriod.evening, 960),
    ('د. امحمد الرمالي', 3, ShiftPeriod.evening, 960),
    ('د. امحمد الرمالي', 1, ShiftPeriod.night, 1200),
  ],
  DateTime.thursday: [
    ('د. أبوبكر طرينة', 1, ShiftPeriod.morning, 570),
    ('د. أحمد سويسي', 2, ShiftPeriod.morning, 570),
    ('د. فاطمة أبوشعالة', 1, ShiftPeriod.evening, 960),
    ('د. محمد أبوشحمة', 2, ShiftPeriod.evening, 900),
    ('د. أحمد سويسي', 3, ShiftPeriod.evening, 900),
  ],
  DateTime.friday: [('د. إيمان عامر', 1, ShiftPeriod.evening, 960)],
};

List<DoctorShift> alBasarSchedule(DateTime selected) {
  final start = DateTime(
    selected.year,
    selected.month,
    selected.day - (selected.weekday - DateTime.saturday + 7) % 7,
  );
  return [
    for (var offset = 0; offset < 7; offset++)
      ..._day(DateTime(start.year, start.month, start.day + offset)),
  ];
}

List<DoctorShift> _day(DateTime date) {
  final dated = sameDay(date, DateTime(2026, 10, 18));
  return [
    for (final entry in _weekly[date.weekday]!)
      DoctorShift(
        name: dated && entry.$3 == ShiftPeriod.night
            ? 'د. أحمد سويسي'
            : entry.$1,
        specialty: 'العيون',
        date: date,
        period: entry.$3,
        startMinutes: entry.$4,
        clinicNumber: entry.$2,
        sourceNote: dated
            ? (entry.$3 == ShiftPeriod.night
                  ? 'إعلان 18 أكتوبر 2026: د. أحمد سويسي بدل د. امحمد الرمالي للفترة الليلية.'
                  : 'حسب إعلان الأحد 18 أكتوبر 2026 المرسل من المستخدم.')
            : 'نمط أسبوعي من صورة غير مؤرخة؛ التواجد في هذا التاريخ يحتاج تأكيدًا من المصحة.',
      ),
  ]..sort((a, b) => a.startMinutes!.compareTo(b.startMinutes!));
}
