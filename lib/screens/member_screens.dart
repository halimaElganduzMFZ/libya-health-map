import 'package:flutter/material.dart';

import '../data/account.dart';
import '../data/appointment_reminders.dart';
import 'payment_screen.dart';
import 'management_screen.dart';
import '../widgets/brand_mark.dart';
import '../widgets/pagination.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});
  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen>
    with WidgetsBindingObserver {
  late Future<List<Map<String, dynamic>>> request;
  final cancelling = <int>{};
  Set<String> reminders = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    request = load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        AuthController.instance.signedIn) {
      setState(() => request = load());
    }
  }

  Future<List<Map<String, dynamic>>> load() async {
    final owner = AuthController.instance.user?.id;
    final rows = <Map<String, dynamic>>[];
    for (var page = 1; ; page++) {
      final response = await AuthController.instance.request(
        'GET',
        '/me/appointments?paged=1&per_page=100&page=$page',
      );
      final items = response is Map
          ? response['items'] as List
          : response as List;
      rows.addAll(items.map((e) => Map<String, dynamic>.from(e as Map)));
      if (response is! Map ||
          items.isEmpty ||
          rows.length >= int.parse('${response['total']}')) {
        break;
      }
      if (owner != AuthController.instance.user?.id) return [];
    }
    if (owner != null && owner == AuthController.instance.user?.id) {
      await AppointmentReminders.sync(owner, rows);
      reminders = (await AppointmentReminders.keys()).toSet();
    }
    return rows;
  }

  Future<void> toggleReminder(Map<String, dynamic> row) async {
    final owner = AuthController.instance.user?.id;
    if (owner == null) return;
    final id = (row['id'] as num).toInt(), key = '$owner:${row['id']}';
    String message;
    if (reminders.contains(key)) {
      await AppointmentReminders.cancel(owner, id);
      message = 'أُلغي التذكير على هذا الهاتف';
    } else {
      final status = await AppointmentReminders.enable(
        userId: owner,
        id: id,
        arrival: AppointmentReminders.arrivalMillis(row),
        doctor: row['doctor_name'] as String,
        facility: row['facility_name'] as String,
      );
      message = status == 'scheduled'
          ? 'تذكير قبل الحضور بنحو 30 دقيقة؛ قد يتأخر بحسب إعدادات الهاتف.'
          : status == 'past'
          ? 'وقت الحضور مضى؛ لا يمكن تفعيل تذكير له.'
          : 'لم يُفعّل التذكير. اسمح بإشعارات التطبيق في إعدادات الهاتف.';
    }
    final keys = (await AppointmentReminders.keys()).toSet();
    if (mounted) {
      setState(() => reminders = keys);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'الإعدادات',
            onPressed: AppointmentReminders.settings,
          ),
        ),
      );
    }
  }

  Future<void> refresh() async {
    final next = load();
    setState(() => request = next);
    await next;
  }

  Future<void> cancel(int id) async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إلغاء طلب الموعد؟'),
        content: const Text('سيظهر الطلب ضمن مواعيدك بحالة «ملغي».'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('الاحتفاظ بالطلب'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إلغاء الطلب'),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted || !cancelling.add(id)) return;
    setState(() {});
    try {
      await AuthController.instance.request(
        'POST',
        '/me/appointments/$id/cancel',
      );
      final owner = AuthController.instance.user?.id;
      if (owner != null) await AppointmentReminders.cancel(owner, id);
      if (mounted) await refresh();
    } on AccountException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => cancelling.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('مواعيدي'),
      automaticallyImplyLeading: false,
      actions: [
        IconButton(
          tooltip: 'تحديث المواعيد',
          onPressed: () => setState(() => request = load()),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: request,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 36, color: brandBlue),
                Text(
                  snapshot.error is AccountException
                      ? (snapshot.error as AccountException).message
                      : 'تعذّر تحميل الطلبات',
                  textAlign: TextAlign.center,
                ),
                TextButton(
                  onPressed: () => setState(() => request = load()),
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data!;
        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(22),
            children: [
              const Text(
                'زياراتك، مرتّبة وواضحة',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'تابع تثبيت الموعد ورقم طابورك والسداد بعد موافقة المرفق.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8793A7)),
              ),
              const SizedBox(height: 22),
              if (rows.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        color: brandBlue,
                        size: 48,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'لا توجد طلبات مواعيد بعد',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'استكشف المرافق والأطباء، ثم اختر «طلب موعد» من ملف الطبيب.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF8793A7)),
                      ),
                    ],
                  ),
                ),
              PagedItems<Map<String, dynamic>>(
                items: rows,
                identity: rows
                    .map((r) => '${r['id']}/${r['status']}')
                    .join(','),
                builder: (context, row, index) => Container(
                  margin: const EdgeInsets.only(bottom: 15),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(color: const Color(0xFFE5ECF7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'طلب #${row['id']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: brandBlue,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: row['status'] == 'cancelled'
                                  ? const Color(0xFFF0F2F7)
                                  : row['status'] == 'confirmed'
                                  ? const Color(0xFFE9F6F0)
                                  : const Color(0xFFFFF4DE),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              switch (row['status']) {
                                'confirmed' => 'الموعد مثبت',
                                'cancelled' => 'ملغي',
                                'rejected' => 'اعتذر المرفق',
                                _ => 'قيد مراجعة المرفق',
                              },
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF927B47),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        row['doctor_name'] as String,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: brandInk,
                        ),
                      ),
                      if (row['queue_number'] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            'رقمك في الطابور: ${row['queue_number']}',
                            style: const TextStyle(
                              fontSize: 20,
                              color: brandBlue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      if ((row['review_note'] as String?)?.isNotEmpty == true)
                        Text(
                          row['review_note'] as String,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8793A7),
                          ),
                        ),
                      if (row['status'] == 'confirmed')
                        Text(
                          row['payment_status'] == 'paid'
                              ? 'السداد مثبت'
                              : row['payment_status'] == 'submitted'
                              ? 'التحويل قيد المراجعة'
                              : 'الرسوم: ${lydAmount(row['fee_minor'] as num?)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF438D96),
                          ),
                        ),
                      if (row['status'] == 'confirmed' &&
                          (row['fee_minor'] as num? ?? 0) > 0)
                        TextButton.icon(
                          onPressed: () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PaymentScreen(
                                  bookingId: (row['id'] as num).toInt(),
                                ),
                              ),
                            );
                            if (mounted) refresh();
                          },
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                          ),
                          label: const Text('خيارات السداد والحساب المصرفي'),
                        ),
                      Text(
                        row['specialty'] as String,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF579F8C),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        row['facility_name'] as String,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 14,
                        runSpacing: 10,
                        children: [
                          _Info(
                            icon: Icons.calendar_today_outlined,
                            value: row['requested_date'] as String,
                          ),
                          _Info(
                            icon: Icons.schedule_rounded,
                            value: (row['arrival_time'] as String).substring(
                              0,
                              5,
                            ),
                          ),
                          _Info(
                            icon: Icons.phone_outlined,
                            value: row['contact_phone'] as String,
                          ),
                        ],
                      ),
                      if (['pending', 'confirmed'].contains(row['status']) &&
                          AppointmentReminders.arrivalMillis(row) >
                              DateTime.now().millisecondsSinceEpoch)
                        TextButton.icon(
                          onPressed: () => toggleReminder(row),
                          icon: Icon(
                            reminders.contains(
                                  '${AuthController.instance.user?.id}:${row['id']}',
                                )
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_none_rounded,
                          ),
                          label: Text(
                            reminders.contains(
                                  '${AuthController.instance.user?.id}:${row['id']}',
                                )
                                ? 'التذكير مفعّل • إيقاف'
                                : 'تفعيل تذكير الحضور',
                          ),
                        ),
                      if (['pending', 'confirmed'].contains(row['status']) &&
                          AppointmentReminders.arrivalMillis(row) >
                              DateTime.now().millisecondsSinceEpoch)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: cancelling.contains(row['id'])
                                ? null
                                : () => cancel((row['id'] as num).toInt()),
                            child: const Text('إلغاء الطلب'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.value});
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: brandBlue),
      const SizedBox(width: 6),
      Text(
        value,
        textDirection: TextDirection.ltr,
        style: const TextStyle(fontSize: 12),
      ),
    ],
  );
}

class MemberAccountScreen extends StatelessWidget {
  const MemberAccountScreen({
    super.key,
    required this.onAppointments,
    required this.onFavorites,
    required this.onSignedOut,
  });
  final VoidCallback onAppointments, onFavorites, onSignedOut;
  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    final user = auth.user;
    return Scaffold(
      appBar: AppBar(
        title: const Text('حسابي'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 34,
                  backgroundColor: Color(0xFFEDF2FD),
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: brandBlue,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  user?.name ?? '',
                  style: const TextStyle(
                    fontSize: 23,
                    color: brandInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  user?.phone ?? '',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Color(0xFF8793A7)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if ([1, 2].contains(user?.roleId)) ...[
            _AccountTile(
              icon: Icons.dashboard_customize_outlined,
              title: 'إدارة المرفق',
              subtitle: 'الحجوزات والأطباء والجداول والإعلانات والتحويلات',
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => const ManagementScreen()),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _AccountTile(
            icon: Icons.favorite_border_rounded,
            title: 'مرافقك المفضلة',
            subtitle: '${auth.favoriteIds.length} مرافق محفوظة',
            onTap: onFavorites,
          ),
          const SizedBox(height: 12),
          _AccountTile(
            icon: Icons.calendar_month_outlined,
            title: 'طلبات مواعيدك',
            subtitle: 'راجع اليوم والساعة وحالة الطلب',
            onTap: onAppointments,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout_rounded),
            label: const Text('تسجيل الخروج'),
            onPressed: () async {
              try {
                await auth.logout();
              } catch (_) {
                /* Local session has still been cleared. */
              }
              onSignedOut();
            },
          ),
        ],
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    tileColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
    leading: Icon(icon, color: brandBlue),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
    trailing: const Icon(
      Icons.chevron_left_rounded,
      textDirection: TextDirection.ltr,
      color: brandBlue,
    ),
  );
}
