import 'package:flutter/material.dart';

import '../data/doctor_schedule.dart';
import 'brand_mark.dart';

const arabicMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
String monthTitle(DateTime date) =>
    '${arabicMonths[date.month - 1]} ${date.year}';

class ScheduleCalendar extends StatelessWidget {
  const ScheduleCalendar({
    super.key,
    required this.selected,
    required this.dates,
    required this.onChanged,
  });
  final DateTime selected;
  final List<DateTime> dates;
  final ValueChanged<DateTime> onChanged;

  Future<void> chooseMonth(BuildContext context) async {
    final result = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF6F8FD),
      showDragHandle: true,
      builder: (_) => _MonthSheet(selected: selected, dates: dates),
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final start = DateTime(
      selected.year,
      selected.month,
      selected.day - (selected.weekday - DateTime.saturday + 7) % 7,
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                monthTitle(selected),
                style: const TextStyle(
                  fontSize: 18,
                  color: brandInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'اختيار تاريخ',
              onPressed: () => chooseMonth(context),
              icon: const Icon(
                Icons.calendar_month_outlined,
                color: brandBlue,
                size: 21,
              ),
            ),
            IconButton(
              tooltip: 'الأسبوع السابق',
              visualDensity: VisualDensity.compact,
              onPressed: () => onChanged(
                DateTime(selected.year, selected.month, selected.day - 7),
              ),
              icon: const Icon(
                Icons.chevron_right_rounded,
                textDirection: TextDirection.ltr,
                color: brandInk,
              ),
            ),
            IconButton(
              tooltip: 'الأسبوع التالي',
              visualDensity: VisualDensity.compact,
              onPressed: () => onChanged(
                DateTime(selected.year, selected.month, selected.day + 7),
              ),
              icon: const Icon(
                Icons.chevron_left_rounded,
                textDirection: TextDirection.ltr,
                color: brandInk,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _DayPill(
                    date: DateTime(start.year, start.month, start.day + i),
                    selected: selected,
                    hasShifts: dates.any(
                      (date) => sameDay(
                        date,
                        DateTime(start.year, start.month, start.day + i),
                      ),
                    ),
                    onTap: () => onChanged(
                      DateTime(start.year, start.month, start.day + i),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.date,
    required this.selected,
    required this.hasShifts,
    required this.onTap,
  });
  final DateTime date, selected;
  final bool hasShifts;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final active = sameDay(date, selected);
    const days = ['إثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت', 'أحد'];
    return Semantics(
      selected: active,
      button: true,
      label: '${date.day} ${monthTitle(date)}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: active ? brandBlue : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: brandBlue.withValues(alpha: .2),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [],
          ),
          child: Column(
            children: [
              Text(
                days[date.weekday - 1],
                style: TextStyle(
                  fontSize: 10,
                  color: active ? Colors.white70 : const Color(0xFF8C99AE),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 19,
                  color: active ? Colors.white : brandInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 9),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hasShifts
                      ? (active ? Colors.white : brandMint)
                      : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthSheet extends StatefulWidget {
  const _MonthSheet({required this.selected, required this.dates});
  final DateTime selected;
  final List<DateTime> dates;
  @override
  State<_MonthSheet> createState() => _MonthSheetState();
}

class _MonthSheetState extends State<_MonthSheet> {
  late DateTime month = DateTime(widget.selected.year, widget.selected.month);
  @override
  Widget build(BuildContext context) {
    final offset = (month.weekday - DateTime.saturday + 7) % 7;
    final length = DateUtils.getDaysInMonth(month.year, month.month);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'الشهر السابق',
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month - 1),
                  ),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
                Expanded(
                  child: Text(
                    monthTitle(month),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      color: brandInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'الشهر التالي',
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month + 1),
                  ),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final day in [
                  'سبت',
                  'أحد',
                  'إثن',
                  'ثلا',
                  'أرب',
                  'خمي',
                  'جمع',
                ])
                  Expanded(
                    child: Text(
                      day,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Color(0xFF8C99AE)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: 55,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: offset + length,
                itemBuilder: (context, index) {
                  if (index < offset) return const SizedBox.shrink();
                  final date = DateTime(
                    month.year,
                    month.month,
                    index - offset + 1,
                  );
                  final active = sameDay(date, widget.selected);
                  return Material(
                    color: active ? brandBlue : Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(15),
                      onTap: () => Navigator.pop(context, date),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${date.day}',
                            style: TextStyle(
                              color: active ? Colors.white : brandInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (widget.dates.any((d) => sameDay(d, date)))
                            Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: active ? Colors.white : brandMint,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, DateUtils.dateOnly(DateTime.now())),
              child: const Text('العودة إلى اليوم'),
            ),
          ],
        ),
      ),
    );
  }
}
