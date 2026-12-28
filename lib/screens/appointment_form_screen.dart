import 'dart:math';

import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/appointment_reminders.dart';
import '../data/directory.dart';
import '../data/doctor_schedule.dart';
import '../widgets/brand_mark.dart';
import '../widgets/schedule_calendar.dart';
import 'auth_screen.dart';

Future<void> requestDoctorAppointment(
  BuildContext context,
  Facility facility,
  DoctorShift shift,
) async {
  if (!await requireLogin(context, reason: 'سجّل دخولك لإكمال طلب الموعد')) {
    return;
  }
  if (!context.mounted) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => AppointmentFormScreen(facility: facility, shift: shift),
    ),
  );
}

class AppointmentFormScreen extends StatefulWidget {
  const AppointmentFormScreen({
    super.key,
    required this.facility,
    required this.shift,
    this.now,
  });
  final Facility facility;
  final DoctorShift shift;
  final DateTime Function()? now;
  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen> {
  final form = GlobalKey<FormState>();
  late final TextEditingController phone;
  late DateTime date;
  late TimeOfDay time;
  late String requestKey;
  bool busy = false, acknowledged = false;
  String? error;
  int? resultId;
  bool remind = true;
  String? reminderMessage;
  DateTime get currentTime => widget.now?.call() ?? DateTime.now();
  @override
  void initState() {
    super.initState();
    phone = TextEditingController(
      text: AuthController.instance.user?.phone ?? '',
    );
    // Preserve the selected roster day, including today or an archived date.
    // An elapsed arrival is rejected explicitly; it never moves to tomorrow.
    date = DateUtils.dateOnly(widget.shift.date);
    final start = widget.shift.startMinutes ?? 9 * 60;
    time = TimeOfDay(hour: start ~/ 60, minute: start % 60);
    requestKey = newRequestKey();
  }

  String newRequestKey() {
    final random = Random.secure();
    return List.generate(
      32,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }

  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final now = DateUtils.dateOnly(currentTime);
    var candidate = date;
    final chosen = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'يوم الحضور المقترح',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'اختر يومًا خلال 90 يومًا. هذا الاختيار لا يؤكد تواجد الطبيب.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8793A7)),
                ),
                const SizedBox(height: 20),
                ScheduleCalendar(
                  selected: candidate,
                  dates: const [],
                  onChanged: (value) {
                    if (!value.isBefore(now) &&
                        !value.isAfter(now.add(const Duration(days: 90)))) {
                      update(() => candidate = value);
                    }
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, candidate),
                    child: const Text('اعتماد اليوم المقترح'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() {
        date = chosen;
        requestKey = newRequestKey();
        acknowledged = false;
        error = null;
      });
    }
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    if (!acknowledged) {
      setState(() => error = 'أكّد أنك فهمت أن الطلب بانتظار التأكيد.');
      return;
    }
    final arrival = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final now = currentTime;
    if (!arrival.isAfter(now)) {
      setState(
        () => error = DateUtils.isSameDay(date, now)
            ? 'ساعة الحضور المختارة مضت اليوم. اختر ساعة لاحقة أو غيّر اليوم يدويًا؛ لم نغيّر يوم موعدك.'
            : 'يوم الحضور المختار مضى. اختر يومًا آخر يدويًا؛ لم نغيّر يوم موعدك.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await AuthController.instance.request(
        'POST',
        '/me/appointments',
        {
          'facility_id': widget.facility.id,
          if (widget.shift.id != null) 'shift_id': widget.shift.id,
          'doctor_name': widget.shift.name,
          'specialty': widget.shift.specialty,
          'contact_phone': normalizePhone(phone.text),
          'requested_date':
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
          'arrival_time':
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
          'request_key': requestKey,
        },
      ) as Map<String, dynamic>;
      final id = (data['id'] as num).toInt();
      if (remind && AuthController.instance.user != null) {
        final status = await AppointmentReminders.enable(
          userId: AuthController.instance.user!.id,
          id: id,
          arrival:
              (data['arrival_epoch_ms'] as num?)?.toInt() ??
              DateTime.parse(
                '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}T${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00+02:00',
              ).millisecondsSinceEpoch,
          doctor: widget.shift.name,
          facility: widget.facility.name,
        );
        reminderMessage = status == 'scheduled'
            ? 'فُعّل تذكير على هذا الهاتف قبل الحضور بنحو 30 دقيقة. قد يتأخر بحسب إعدادات الهاتف.'
            : 'حُفظ الطلب. لم يُفعّل التذكير؛ يمكنك تفعيله من مواعيدي وإعدادات إشعارات الهاتف.';
      }
      if (mounted) setState(() => resultId = id);
    } on AccountException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('طلب موعد')),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            if (resultId != null) ...[
              const SizedBox(height: 36),
              const Icon(
                Icons.task_alt_rounded,
                size: 64,
                color: Color(0xFF579F8C),
              ),
              const SizedBox(height: 18),
              const Text(
                'حُفظ طلبك',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              Text(
                'رقم الطلب #$resultId',
                textAlign: TextAlign.center,
                style: const TextStyle(color: brandBlue),
              ),
              const SizedBox(height: 18),
              const Text(
                'طلبك قيد مراجعة المرفق. تابع «مواعيدي» لمعرفة تثبيت الموعد ورقم الطابور، ثم خيارات السداد المتاحة.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (reminderMessage != null)
                Text(reminderMessage!, textAlign: TextAlign.center),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('العودة لبيانات الطبيب'),
              ),
            ] else ...[
              const Text(
                'خطوة أقرب إلى زيارتك',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'راجع بيانات التواصل واختر يوم وساعة الحضور المقترحين.',
                style: TextStyle(color: Color(0xFF8793A7), fontSize: 13),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      color: brandBlue,
                      size: 30,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.shift.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: brandInk,
                      ),
                    ),
                    Text(
                      widget.shift.specialty,
                      style: const TextStyle(color: Color(0xFF579F8C)),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.facility.name,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      widget.facility.address,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8793A7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              TextFormField(
                controller: phone,
                onChanged: (_) => requestKey = newRequestKey(),
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: 'رقم التواصل للموعد',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                validator: (v) =>
                    validPhone(v ?? '') ? null : 'أدخل رقم هاتف ليبي صحيحًا',
              ),
              const SizedBox(height: 18),
              _ChoiceTile(
                icon: Icons.calendar_month_outlined,
                label: 'يوم الحضور المقترح',
                value: '${date.day} ${monthTitle(date)}',
                onTap: busy ? null : chooseDate,
              ),
              const SizedBox(height: 12),
              _ChoiceTile(
                icon: Icons.schedule_rounded,
                label: 'ساعة الحضور المقترحة',
                value:
                    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                onTap: busy
                    ? null
                    : () async {
                        final chosen = await showTimePicker(
                          context: context,
                          initialTime: time,
                          helpText: 'ساعة الحضور المقترحة',
                          cancelText: 'رجوع',
                          confirmText: 'اختيار',
                          builder: (context, child) => MediaQuery(
                            data: MediaQuery.of(context)
                                .copyWith(alwaysUse24HourFormat: true),
                            child: child!,
                          ),
                        );
                        if (chosen != null && mounted) {
                          setState(() {
                            time = chosen;
                            requestKey = newRequestKey();
                            acknowledged = false;
                            error = null;
                          });
                        }
                      },
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4DE),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Text(
                  'هذا طلب بوقت مقترح، وليس حجزًا مؤكدًا أو دليلًا على تواجد الطبيب. لا يوجد ربط مباشر بنظام حجوزات المرفق حاليًا؛ تواصل معه لتأكيد الموعد.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8D7444)),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(
                  Icons.notifications_active_outlined,
                  color: brandBlue,
                ),
                title: const Text(
                  'ذكّرني قبل الحضور بنحو 30 دقيقة',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'على هذا الهاتف؛ قد يتأخر التنبيه بحسب إعدادات الطاقة. الموعد المقترح يحتاج تأكيد المرفق.',
                  style: TextStyle(fontSize: 11),
                ),
                value: remind,
                onChanged: busy ? null : (v) => setState(() => remind = v),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'أفهم أن الموعد يحتاج تأكيد المرفق',
                  style: TextStyle(fontSize: 12),
                ),
                value: acknowledged,
                onChanged: busy
                    ? null
                    : (v) => setState(() => acknowledged = v ?? false),
              ),
              if (error != null)
                Text(error!, style: const TextStyle(color: Color(0xFFB75E57))),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: busy ? null : submit,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.event_available_outlined),
                label: Text(busy ? 'جارٍ حفظ الطلب…' : 'حفظ طلب الموعد'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(17),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });
  final IconData icon;
  final String label, value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    tileColor: Colors.white,
    leading: Icon(icon, color: brandBlue),
    title: Text(
      label,
      style: const TextStyle(fontSize: 12, color: Color(0xFF8793A7)),
    ),
    subtitle: Text(
      value,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: brandInk,
      ),
    ),
    trailing: const Icon(Icons.keyboard_arrow_down_rounded, color: brandBlue),
  );
}
