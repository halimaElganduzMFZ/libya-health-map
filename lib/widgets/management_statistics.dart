import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'brand_mark.dart';
import 'management_calendar.dart';
import 'management_workspace.dart';
import 'pagination.dart';

class ManagementStatistics extends StatefulWidget {
  const ManagementStatistics({
    super.key,
    required this.initial,
    required this.load,
    required this.onBookings,
  });
  final Map<String, dynamic> initial;
  final Future<Map<String, dynamic>> Function(Map<String, String>) load;
  final ValueChanged<Map<String, String>> onBookings;
  @override
  State<ManagementStatistics> createState() => _ManagementStatisticsState();
}

class _ManagementStatisticsState extends State<ManagementStatistics> {
  late Map<String, dynamic> data = widget.initial;
  String section = '', period = '30';
  bool busy = false;
  String? error;
  int run = 0, dayPage = 1;
  int n(dynamic v) => int.tryParse('$v') ?? 0;
  @override
  void initState() {
    super.initState();
    final from = DateTime.tryParse('${data['from']}');
    final to = DateTime.tryParse('${data['to']}');
    final days = from == null || to == null
        ? 30
        : to.difference(from).inDays + 1;
    period = [1, 7, 30].contains(days) ? '$days' : 'custom';
  }

  @override
  void didUpdateWidget(covariant ManagementStatistics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial && period == '30') {
      data = widget.initial;
    }
  }

  Future<void> changePeriod(String value) async {
    final today =
        DateTime.tryParse('${data['today']}') ??
        DateUtils.dateOnly(DateTime.now());
    DateTime from = today.subtract(
          Duration(days: (int.tryParse(value) ?? 30) - 1),
        ),
        to = today;
    if (value == 'custom') {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
        initialDateRange: DateTimeRange(
          start: DateTime.parse('${data['from']}'),
          end: DateTime.parse('${data['to']}'),
        ),
        helpText: 'فترة الإحصائيات (حتى سنة)',
        saveText: 'عرض',
      );
      if (range == null || !mounted) return;
      from = range.start;
      to = range.end;
    }
    final id = ++run;
    setState(() {
      busy = true;
      period = value;
      error = null;
    });
    try {
      final next = await widget.load({
        'from': managementDate(from),
        'to': managementDate(to),
      });
      if (mounted && id == run) {
        setState(() {
          data = next;
          busy = false;
          dayPage = 1;
        });
      }
    } catch (_) {
      if (mounted && id == run) {
        setState(() {
          busy = false;
          error = 'تعذر تحميل الفترة. اختر مدة لا تتجاوز سنة وأعد المحاولة.';
        });
      }
    }
  }

  Widget kpi(
    String title,
    String value,
    String detail,
    Widget icon,
    Color color, {
    VoidCallback? tap,
  }) => Card(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Color(0xFFE3EAF5)),
    ),
    child: InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IconTheme(
                    data: IconThemeData(color: color, size: 20),
                    child: icon,
                  ),
                ),
                const Spacer(),
                if (tap != null)
                  const Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: Color(0xFF8290A7),
                  ),
              ],
            ),
            const SizedBox(height: 9),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            Text(
              detail,
              style: const TextStyle(fontSize: 10, color: Color(0xFF8290A7)),
            ),
          ],
        ),
      ),
    ),
  );
  Widget panel(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFE3EAF5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final counts = Map<String, dynamic>.from(
      data['booking_counts'] as Map? ?? {},
    );
    final team = Map<String, dynamic>.from(data['team'] as Map? ?? {});
    final sessions = Map<String, dynamic>.from(data['sessions'] as Map? ?? {});
    final money = Map<String, dynamic>.from(
      data['verified_payments'] as Map? ?? {},
    );
    final payments = Map<String, dynamic>.from(
      data['payment_counts'] as Map? ?? {},
    );
    final daily = (data['daily'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final total = n(data['total_bookings']);
    final rate = total == 0
        ? 0
        : (n(counts['confirmed']) * 100 / total).round();
    final cards = <Widget>[
      if (section == '' || section == 'bookings') ...[
        kpi(
          'إجمالي الحجوزات',
          '$total',
          'حسب يوم الموعد',
          const Icon(Icons.event_note_outlined),
          brandBlue,
          tap: () => widget.onBookings({
            'status': '',
            'from': '${data['from']}',
            'to': '${data['to']}',
          }),
        ),
        kpi(
          'الحجوزات المثبتة',
          '${n(counts['confirmed'])}',
          'خلال الفترة المختارة',
          const Icon(Icons.event_available_outlined),
          const Color(0xFF198774),
          tap: () => widget.onBookings({
            'status': 'confirmed',
            'from': '${data['from']}',
            'to': '${data['to']}',
          }),
        ),
        kpi(
          'غير المؤكدة',
          '${n(counts['pending'])}',
          'بانتظار قرار المرفق',
          const Icon(Icons.hourglass_bottom_rounded),
          const Color(0xFFBD851B),
          tap: () => widget.onBookings({
            'status': 'pending',
            'from': '${data['from']}',
            'to': '${data['to']}',
          }),
        ),
        kpi(
          'الملغاة والمعتذر عنها',
          '${n(counts['cancelled']) + n(counts['rejected'])}',
          'ضمن الفترة',
          const Icon(Icons.event_busy_outlined),
          const Color(0xFFB2696A),
        ),
      ],
      if (section == 'team') ...[
        kpi(
          'الأطباء',
          '${n(team['doctors'])}',
          'أطباء المرفق النشطون',
          const MedicalCrescentIcon(),
          brandBlue,
        ),
        kpi(
          'العيادات',
          '${n(team['clinics'])}',
          'تخصصات الفريق النشط',
          const Icon(Icons.meeting_room_outlined),
          const Color(0xFF198774),
        ),
        kpi(
          'فترات العمل المؤرخة',
          '${n(sessions['sessions'])}',
          'ضمن الفترة المختارة',
          const Icon(Icons.schedule_rounded),
          brandBlue,
        ),
        kpi(
          'فترات بسعة حجز',
          '${n(sessions['open_sessions'])}',
          'سعتها أكبر من صفر',
          const Icon(Icons.groups_outlined),
          const Color(0xFFBD851B),
        ),
      ],
      if (section == 'payments') ...[
        kpi(
          'المبالغ المتحقق منها',
          managementMoney(money['amount_minor']),
          'وفق تاريخ التحقق من التحويل',
          const Icon(Icons.account_balance_outlined),
          const Color(0xFF198774),
        ),
        kpi(
          'تحويلات تحقق منها',
          '${n(money['count'])}',
          'خلال الفترة المختارة',
          const Icon(Icons.verified_outlined),
          brandBlue,
        ),
        kpi(
          'طلبات تحويل للمراجعة',
          '${n(payments['submitted'])}',
          'سجلت خلال الفترة',
          const Icon(Icons.receipt_long_outlined),
          const Color(0xFFBD851B),
        ),
        kpi(
          'مراجع تحويل مرفوضة',
          '${n(payments['rejected'])}',
          'سجلت خلال الفترة',
          const Icon(Icons.rule_outlined),
          const Color(0xFFB2696A),
        ),
      ],
    ];
    final chartRows = [...daily]
      ..sort((a, b) => '${a['day']}'.compareTo('${b['day']}'));
    final byDay = {for (final r in chartRows) '${r['day']}': n(r['total'])};
    final values = <double>[];
    final first = DateTime.tryParse('${data['from']}'),
        last = DateTime.tryParse('${data['to']}');
    if (first != null && last != null) {
      for (
        var day = first;
        !day.isAfter(last) && values.length < 366;
        day = day.add(const Duration(days: 1))
      ) {
        values.add((byDay[managementDate(day)] ?? 0).toDouble());
      }
    }
    final dailyPage = daily.skip((dayPage - 1) * 7).take(7).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF254678), Color(0xFF3D879A)],
            ),
            borderRadius: BorderRadius.circular(25),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'نبض المؤسسة',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'نظرة واضحة على الحجوزات والفريق والتحويلات',
                style: TextStyle(color: Color(0xFFD9E7FA), fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '${data['from']} — ${data['to']}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ManagementTabs(
          values: const {
            '1': 'اليوم',
            '7': '7 أيام',
            '30': '30 يومًا',
            'custom': 'فترة مخصصة',
          },
          selected: period,
          onChanged: busy ? (_) {} : changePeriod,
        ),
        const SizedBox(height: 9),
        ManagementTabs(
          values: const {
            '': 'نظرة عامة',
            'bookings': 'الحجوزات',
            'team': 'الفريق والعيادات',
            'payments': 'التحويلات',
          },
          selected: section,
          onChanged: (v) => setState(() => section = v),
        ),
        if (busy) const LinearProgressIndicator(minHeight: 2),
        if (error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) => GridView.count(
            crossAxisCount: constraints.maxWidth >= 650 ? 4 : 2,
            mainAxisSpacing: 5,
            crossAxisSpacing: 5,
            mainAxisExtent:
                196 *
                math.max(1, MediaQuery.textScalerOf(context).scale(14) / 14),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: cards,
          ),
        ),
        if (section == '' || section == 'bookings') ...[
          panel('حركة الحجوزات', [
            if (total == 0)
              const Text('لا توجد حجوزات في الفترة المختارة.')
            else ...[
              SizedBox(
                height: 140,
                child: CustomPaint(
                  painter: _TrendPainter(values),
                  size: Size.infinite,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${data['from']}', style: const TextStyle(fontSize: 10)),
                  Text('${data['to']}', style: const TextStyle(fontSize: 10)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'نسبة التثبيت $rate٪',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 7),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: rate / 100,
                minHeight: 7,
                backgroundColor: const Color(0xFFEDF2FA),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'الأعداد حسب تاريخ الموعد. نسبة التثبيت من جميع حجوزات الفترة.',
              style: TextStyle(fontSize: 11, color: Color(0xFF8290A7)),
            ),
          ]),
          panel('التفصيل حسب الأيام', [
            if (daily.isEmpty)
              const Text('ستظهر الأيام هنا بعد تسجيل الحجوزات.'),
            for (final r in dailyPage)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${r['day']}'),
                subtitle: Text(
                  '${r['confirmed']} مثبت • ${r['pending']} غير مؤكد',
                ),
                trailing: Text(
                  '${r['total']}',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: brandBlue,
                  ),
                ),
              ),
            if (daily.isNotEmpty)
              PageNavigator(
                page: dayPage,
                total: daily.length,
                pageSize: 7,
                onPage: (p) => setState(() => dayPage = p),
              ),
          ]),
        ],
        if (section == 'team')
          panel('أكثر 10 أطباء حجزًا في الفترة', [
            if ((data['top_doctors'] as List? ?? []).isEmpty)
              const Text('لا توجد حجوزات للمقارنة خلال الفترة.'),
            for (final d in data['top_doctors'] as List? ?? [])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const MedicalCrescentIcon(color: brandBlue),
                title: Text('${d['name']}'),
                subtitle: Text('${d['confirmed']} موعد مثبت'),
                trailing: Text('${d['total']} حجز'),
              ),
          ]),
        if (section == 'payments')
          panel('قراءة المبالغ', [
            const Text(
              'تظهر المبالغ التي تحقق مسؤول المرفق من وصولها، بحسب تاريخ التحقق. عداد طلبات التحويل يعتمد تاريخ تسجيل الطلب. الأرقام سجل للتحويل اليدوي داخل التطبيق.',
            ),
          ]),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.values);
  final List<double> values;
  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = math.max(1.0, values.fold<double>(0, math.max));
    final grid = Paint()
      ..color = const Color(0xFFE8EDF6)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = 8 + (size.height - 16) * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (values.isEmpty) return;
    final line = Path();
    for (var i = 0; i < values.length; i++) {
      final point = Offset(
        values.length == 1
            ? size.width / 2
            : i * size.width / (values.length - 1),
        size.height - 8 - values[i] / maxValue * (size.height - 20),
      );
      if (i == 0) {
        line.moveTo(point.dx, point.dy);
      } else {
        line.lineTo(point.dx, point.dy);
      }
    }
    final fill = Path.from(line)
      ..lineTo(values.length == 1 ? size.width / 2 : size.width, size.height)
      ..lineTo(values.length == 1 ? size.width / 2 : 0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x445279CF), Color(0x045279CF)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = brandBlue
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (values.length == 1) {
      canvas.drawCircle(
        Offset(
          size.width / 2,
          size.height - 8 - values.first / maxValue * (size.height - 20),
        ),
        4,
        Paint()..color = brandBlue,
      );
    }
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) => oldDelegate.values != values;
}
