import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/account.dart';
import '../widgets/brand_mark.dart';

String lydAmount(num? minor) =>
    '${((minor ?? 0) / 1000).toStringAsFixed(3)} د.ل';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.bookingId});
  final int bookingId;
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late Future<Map<String, dynamic>> request;
  final reference = TextEditingController();
  bool busy = false;
  String? error;
  Future<Map<String, dynamic>> load() async => Map<String, dynamic>.from(
    await AuthController.instance.request(
      'GET',
      '/me/appointments/${widget.bookingId}/payment',
    ) as Map,
  );
  @override
  void initState() {
    super.initState();
    request = load();
  }

  @override
  void dispose() {
    reference.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (reference.text.trim().length < 4) {
      setState(() => error = 'أدخل مرجع التحويل كما يظهر في تطبيق المصرف.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await AuthController.instance.request(
        'POST',
        '/me/appointments/${widget.bookingId}/payment',
        {'reference': reference.text.trim()},
      );
      if (!mounted) return;
      setState(() => request = load());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'أرسل مرجع التحويل للمراجعة؛ يُثبت السداد بعد تحقق المرفق من وصول المبلغ.',
          ),
        ),
      );
    } on AccountException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget bankField(String label, String? value) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
              SelectableText(
                value?.isNotEmpty == true ? value! : 'غير مضاف',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        if (value?.isNotEmpty == true)
          IconButton(
            tooltip: 'نسخ $label',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value!));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('نُسخ $label')));
            },
            icon: const Icon(
              Icons.copy_rounded,
              color: Colors.white70,
              size: 18,
            ),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('سداد الموعد')),
    body: FutureBuilder<Map<String, dynamic>>(
      future: request,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                snapshot.error is AccountException
                    ? (snapshot.error as AccountException).message
                    : 'تعذّر عرض خيارات السداد',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data!,
            bank = Map<String, dynamic>.from(data['bank'] as Map),
            ready = data['bank_ready'] == true,
            status = data['payment_status'] as String;
        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
            children: [
              const Text(
                'موعد مثبت، وخيارات واضحة',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'رسوم الزيارة: ${lydAmount(data['fee_minor'] as num?)}',
                style: const TextStyle(
                  fontSize: 17,
                  color: brandBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF5279CF), Color(0xFF365889)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.account_balance_outlined,
                          color: Colors.white,
                          size: 27,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'الحساب المصرفي للمرفق',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        BrandMark(size: 25),
                      ],
                    ),
                    Text(
                      bank['name'] as String,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    bankField('المصرف', bank['bank_name'] as String?),
                    bankField(
                      'اسم صاحب الحساب',
                      bank['bank_account_name'] as String?,
                    ),
                    bankField(
                      'رقم الحساب',
                      bank['bank_account_number'] as String?,
                    ),
                    if ((bank['bank_iban'] as String?)?.isNotEmpty == true)
                      bankField('IBAN', bank['bank_iban'] as String?),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'اختر طريقة الدفع',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: brandInk,
                ),
              ),
              const SizedBox(height: 8),
              for (final method in <(String, IconData, Color)>[
                (
                  'تحويل إلى الحساب المصرفي / LyPay',
                  Icons.account_balance_outlined,
                  const Color(0xFF438D96),
                ),
                (
                  'بطاقة مصرفية (أونلاين)',
                  Icons.credit_card_rounded,
                  const Color(0xFF6B62A0),
                ),
                ('صحارى باي', Icons.payments_outlined, const Color(0xFFAC8B4F)),
                (
                  'مصرفي باي',
                  Icons.account_balance_wallet_outlined,
                  const Color(0xFF5279CF),
                ),
                (
                  'موبي كاش',
                  Icons.phone_android_rounded,
                  const Color(0xFF438D96),
                ),
                ('يسر باي', Icons.wallet_outlined, const Color(0xFF527B87)),
              ])
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE5ECF7)),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: method.$3.withValues(alpha: .1),
                      child: Icon(method.$2, color: method.$3),
                    ),
                    title: Text(
                      method.$1,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      method.$2 == Icons.account_balance_outlined
                          ? (ready
                                ? 'تحويل خارجي ثم إرسال المرجع للمراجعة'
                                : 'بانتظار إضافة حساب المرفق وتفعيل التحويل')
                          : 'بانتظار ربط بوابة الدفع بالمرفق',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF8793A7),
                      ),
                    ),
                    trailing: Icon(
                      method.$2 == Icons.account_balance_outlined && ready
                          ? Icons.check_circle_outline_rounded
                          : Icons.lock_outline_rounded,
                      size: 20,
                      color: method.$3,
                    ),
                  ),
                ),
              if (status == 'paid')
                const ListTile(
                  leading: Icon(
                    Icons.verified_outlined,
                    color: Color(0xFF438D96),
                  ),
                  title: Text('تم التحقق من السداد'),
                )
              else if (status == 'submitted')
                const ListTile(
                  leading: Icon(Icons.hourglass_top_rounded, color: brandBlue),
                  title: Text('مرجع التحويل قيد مراجعة المرفق'),
                  subtitle: Text(
                    'لم يُثبت السداد بعد؛ تحقق من الحالة في مواعيدي.',
                  ),
                )
              else if (ready && (data['fee_minor'] as num? ?? 0) > 0) ...[
                const SizedBox(height: 12),
                const Text(
                  'بعد إجراء التحويل من تطبيق مصرفك، أدخل مرجع العملية. لا تدخل رقم البطاقة أو PIN أو رمز OTP هنا.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8793A7)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reference,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'مرجع التحويل',
                    prefixIcon: Icon(Icons.receipt_long_outlined),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                  ),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: const TextStyle(color: Color(0xFFAD655C)),
                  ),
                FilledButton.icon(
                  onPressed: busy ? null : submit,
                  icon: const Icon(Icons.send_outlined),
                  label: Text(busy ? 'جارٍ الإرسال…' : 'إرسال المرجع للمرفق'),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
