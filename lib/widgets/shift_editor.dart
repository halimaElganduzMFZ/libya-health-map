import 'package:flutter/material.dart';

import '../data/account.dart';

import 'management_calendar.dart';
import 'management_workspace.dart';
import 'pagination.dart';

/// Creates dated work sessions. Opening a queue is an explicit staff choice;
/// no medical capacity is invented for imported schedules or new facilities.
class ShiftEditor extends StatefulWidget {
  const ShiftEditor({
    super.key,
    required this.date,
    required this.doctors,
    required this.save,
    this.existing,
  });
  final DateTime date;
  final List<Map<String, dynamic>> doctors;
  final Map<String, dynamic>? existing;
  final Future<bool> Function(Map<String, dynamic>) save;
  @override
  State<ShiftEditor> createState() => _ShiftEditorState();
}

class _ShiftEditorState extends State<ShiftEditor> {
  late DateTime date = widget.date;
  late String period = '${widget.existing?['period'] ?? 'morning'}';
  late int start = int.tryParse('${widget.existing?['start_minutes']}') ?? 540;
  late int end = int.tryParse('${widget.existing?['end_minutes']}') ?? 780;
  late bool open = (int.tryParse('${widget.existing?['max_cases']}') ?? 0) > 0;
  late final capacity = TextEditingController(
    text: widget.existing?['max_cases']?.toString() ?? '',
  );
  late final fee = TextEditingController(
    text: ((num.tryParse('${widget.existing?['fee_minor']}') ?? 0) / 1000)
        .toStringAsFixed(3),
  );
  Map<String, dynamic>? doctor;
  String specialty = '', query = '';
  String? error;
  final firstDoctorKey = GlobalKey();
  final clinicFiltersKey = GlobalKey();
  final firstDoctorFocus = FocusNode(debugLabel: 'أول طبيب في العيادة');
  int step = 0;
  bool saving = false;
  int doctorPage = 1;
  bool get editing => widget.existing != null;
  bool get editableHours =>
      !editing ||
      (widget.existing?['schedule_date'] != null &&
          widget.existing?['start_minutes'] != null &&
          widget.existing?['end_minutes'] != null);
  @override
  void initState() {
    super.initState();
    if (editing) step = 2;
  }

  @override
  void dispose() {
    capacity.dispose();
    fee.dispose();
    firstDoctorFocus.dispose();
    super.dispose();
  }

  void chooseClinic(String value) {
    FocusScope.of(context).unfocus();
    setState(() {
      specialty = value;
      doctorPage = 1;
      if (doctor != null && value.isNotEmpty && doctor!['specialty'] != value) {
        doctor = null;
      }
      error = null;
    });
    revealManagementResult(
      firstDoctorKey,
      firstDoctorFocus,
      afterFilterKey: clinicFiltersKey,
    );
  }

  Widget doctorResult(Map<String, dynamic> item, {required bool first}) {
    final selected = doctor?['assignment_id'] == item['assignment_id'];
    final card = Card(
      color: selected ? const Color(0xFFEDF3FF) : Colors.white,
      child: ListTile(
        focusNode: first ? firstDoctorFocus : null,
        leading: Icon(
          selected ? Icons.check_circle_rounded : Icons.person_outline_rounded,
          color: const Color(0xFF5279CF),
        ),
        title: Text('${item['full_name']}'),
        subtitle: Text('${item['specialty']}'),
        onTap: () => setState(() {
          doctor = item;
          error = null;
        }),
      ),
    );
    return first ? KeyedSubtree(key: firstDoctorKey, child: card) : card;
  }

  Future<void> pickTime(bool first) async {
    final minutes = first ? start : end;
    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
      ),
      helpText: first ? 'بداية الدوام' : 'نهاية الدوام',
      cancelText: 'رجوع',
      confirmText: 'اختيار',
    );
    if (mounted && result != null) {
      setState(() {
        if (first) {
          start = result.hour * 60 + result.minute;
        } else {
          end = result.hour * 60 + result.minute;
        }
        error = null;
      });
    }
  }

  Future<void> next() async {
    setState(() => error = null);
    if (step == 0 && doctor == null) {
      setState(() => error = 'اختر الطبيب من القائمة أولًا.');
      return;
    }
    if (step == 1 && end <= start) {
      setState(
        () => error = 'يجب أن تكون نهاية الدوام بعد بدايته في اليوم نفسه.',
      );
      return;
    }
    if (step < 2) {
      setState(() => step++);
      return;
    }
    final normalizedCapacity = managementSearch(capacity.text.trim());
    final n = open ? int.tryParse(normalizedCapacity) : 0;
    final money = managementSearch(fee.text.trim());
    if (n == null || (open && n < 1) || n > 1000) {
      setState(() => error = 'أدخل عدد الحالات من 1 إلى 1000 لفتح الطابور.');
      return;
    }
    if (!RegExp(r'^\d+(?:\.\d{1,3})?$').hasMatch(money)) {
      setState(
        () => error = 'أدخل الرسوم بالدينار، بحد أقصى ثلاث خانات بعد النقطة.',
      );
      return;
    }
    final parts = money.split('.');
    final amount =
        int.parse(parts[0]) * 1000 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(3, '0')));
    if (amount > 100000000) {
      setState(() => error = 'قيمة الرسوم أكبر من الحد المسموح.');
      return;
    }
    final payload = <String, dynamic>{
      'max_cases': n,
      'fee_minor': amount,
      if (!editing)
        'facility_doctor_id': int.parse('${doctor!['assignment_id']}'),
      if (editableHours) ...{
        'schedule_date': managementDate(date),
        'period': period,
        'start_minutes': start,
        'end_minutes': end,
      },
    };
    setState(() => saving = true);
    try {
      final ok = await widget.save(payload);
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context);
        return;
      }
      setState(() {
        saving = false;
        error = 'لم يُحفظ التعديل. راجع رسالة الخادم وعدد الحجوزات الحالية ثم أعد المحاولة.';
      });
    } on AccountException catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'تعذر حفظ الفترة. تحقق من الاتصال وأعد المحاولة.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final specialties =
        widget.doctors.map((d) => '${d['specialty']}').toSet().toList()..sort();
    final doctors = widget.doctors
        .where(
          (d) =>
              (specialty.isEmpty || d['specialty'] == specialty) &&
              managementMatches(d, query),
        )
        .toList();
    final name =
        '${widget.existing?['doctor_name'] ?? doctor?['full_name'] ?? 'اختر الطبيب'}';
    return PopScope(
      canPop: !saving,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .9,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          editing ? 'إدارة الفترة والطابور' : 'فترة عمل جديدة',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'إغلاق',
                        onPressed: saving ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsetsDirectional.only(end: 6),
                            height: 4,
                            decoration: BoxDecoration(
                              color: i <= step
                                  ? const Color(0xFF5279CF)
                                  : const Color(0xFFE5ECF7),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(
                    '${step + 1} / 3 • ${['العيادة والطبيب', 'اليوم وساعات العمل', 'السعة وتأكيد الطابور'][step]}',
                    style: const TextStyle(color: Color(0xFF77859B)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  if (step == 0) ...[
                    Text(
                      managementDayLabel(date),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      onChanged: (v) => setState(() {
                        query = v;
                        doctorPage = 1;
                      }),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.person_search_outlined),
                        labelText: 'ابحث عن الطبيب أو التخصص',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      key: clinicFiltersKey,
                      spacing: 6,
                      children: [
                        for (final s in ['', ...specialties])
                          ChoiceChip(
                            label: Text(s.isEmpty ? 'كل العيادات' : s),
                            selected: specialty == s,
                            onSelected: (_) => chooseClinic(s),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (doctors.isEmpty)
                      Focus(
                        key: firstDoctorKey,
                        focusNode: firstDoctorFocus,
                        child: const Text(
                          'لا توجد نتائج. أضف الطبيب في قسم الأطباء إن لم يكن مسجلًا.',
                        ),
                      ),
                    for (
                      var i = 0;
                      i < doctors.skip((doctorPage - 1) * 10).take(10).length;
                      i++
                    )
                      doctorResult(
                        doctors[(doctorPage - 1) * 10 + i],
                        first: i == 0,
                      ),
                    if (doctors.isNotEmpty)
                      PageNavigator(
                        page: doctorPage,
                        total: doctors.length,
                        pageSize: 10,
                        onPage: (p) {
                          setState(() => doctorPage = p);
                          revealManagementResult(
                            firstDoctorKey,
                            firstDoctorFocus,
                            afterFilterKey: clinicFiltersKey,
                          );
                        },
                      ),
                  ],
                  if (step == 1) ...[
                    ManagementCalendar(
                      selected: date,
                      onSelected: (d) => setState(() => date = d),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        for (final p in managementPeriods.entries)
                          ChoiceChip(
                            label: Text(p.value),
                            selected: period == p.key,
                            onSelected: (_) => setState(() {
                              period = p.key;
                              final hours = {
                                'morning': [540, 780],
                                'midday': [720, 960],
                                'evening': [960, 1200],
                                'night': [1200, 1439],
                              }[p.key]!;
                              start = hours[0];
                              end = hours[1];
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickTime(true),
                            icon: const Icon(Icons.schedule),
                            label: Text('من ${managementClock(start)}'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickTime(false),
                            icon: const Icon(Icons.schedule),
                            label: Text('إلى ${managementClock(end)}'),
                          ),
                        ),
                      ],
                    ),
                    const Text(
                      'يمكنك تعديل الساعات بعد اختيار الفترة.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8290A7)),
                    ),
                  ],
                  if (step == 2) ...[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDF3FF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${widget.existing?['specialty'] ?? doctor?['specialty'] ?? ''}',
                          ),
                          const SizedBox(height: 10),
                          Text(
                            editableHours
                                ? '${managementDayLabel(date)} • ${managementClock(start)} — ${managementClock(end)}'
                                : 'مرجع أسبوعي — الساعات والتاريخ غير مكتملين',
                          ),
                          if (editableHours)
                            TextButton(
                              onPressed: saving
                                  ? null
                                  : () => setState(() => step = 1),
                              child: const Text('تعديل اليوم والساعات'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'فتح طابور الحجز',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'يصبح الحجز متاحًا بعد تحديد السعة وحفظ الفترة.',
                      ),
                      value: open,
                      onChanged: saving
                          ? null
                          : (v) => setState(() => open = v),
                    ),
                    if (open) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: capacity,
                        onChanged: (_) => setState(() => error = null),
                        enabled: !saving,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'العدد الأقصى للحالات',
                          helperText:
                              'الطلبات قيد المراجعة والمثبتة تُحتسب ضمن العدد.',
                          prefixIcon: Icon(Icons.groups_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    TextField(
                      controller: fee,
                      onChanged: (_) => setState(() => error = null),
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'رسوم الزيارة بالدينار الليبي',
                        prefixIcon: Icon(Icons.payments_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      open
                          ? 'عند اكتمال العدد يمنع الخادم استقبال طلبات إضافية. رقم الطابور يمنح عند الحجز.'
                          : 'ستُحفظ الفترة مع بقاء الحجز مغلقًا.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF77859B),
                      ),
                    ),
                    if (!editableHours)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'لإضافة موعد مؤرخ وساعات واضحة، أنشئ فترة جديدة من التقويم.',
                        ),
                      ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  22,
                  10,
                  22,
                  16 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Row(
                  children: [
                    if (step > 0 && !editing) ...[
                      OutlinedButton(
                        onPressed: saving ? null : () => setState(() => step--),
                        child: const Text('رجوع'),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: saving ? null : next,
                        icon: saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                step == 2
                                    ? Icons.check_rounded
                                    : Icons.arrow_back_rounded,
                              ),
                        label: Text(
                          saving
                              ? 'جارٍ الحفظ…'
                              : step == 2
                              ? (open ? 'حفظ وفتح الحجز' : 'حفظ الفترة')
                              : 'متابعة',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
