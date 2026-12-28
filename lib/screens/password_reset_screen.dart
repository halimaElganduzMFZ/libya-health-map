import 'package:flutter/material.dart';

import '../data/account.dart';
import '../widgets/brand_mark.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key, this.initialPhone = ''});
  final String initialPhone;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final form = GlobalKey<FormState>();
  late final phone = TextEditingController(text: widget.initialPhone);
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool busy = false, hidden = true, confirmationHidden = true, done = false;
  String? error;

  @override
  void dispose() {
    phone.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await AuthController.instance.resetPassword(
        phone: phone.text,
        newPassword: password.text,
        confirmation: confirmation.text,
      );
      if (!mounted) return;
      password.clear();
      confirmation.clear();
      setState(() => done = true);
    } on AccountException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر الاتصال. حاول مجددًا.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: brandBlue, size: 21),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),
      borderSide: const BorderSide(color: Color(0xFFE0E7F3)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),
      borderSide: const BorderSide(color: Color(0xFFE0E7F3)),
    ),
  );

  Widget passwordField({required bool confirm}) => TextFormField(
    key: ValueKey(confirm ? 'reset-confirmation' : 'reset-password'),
    controller: confirm ? confirmation : password,
    enabled: !busy,
    obscureText: confirm ? confirmationHidden : hidden,
    enableSuggestions: false,
    autocorrect: false,
    autofillHints: const [AutofillHints.newPassword],
    textInputAction: confirm ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: confirm ? (_) => submit() : null,
    decoration:
        decoration(
          confirm ? 'تأكيد كلمة المرور الجديدة' : 'كلمة المرور الجديدة',
          Icons.lock_outline_rounded,
        ).copyWith(
          errorMaxLines: 2,
          suffixIcon: IconButton(
            tooltip: (confirm ? confirmationHidden : hidden)
                ? 'إظهار كلمة المرور'
                : 'إخفاء كلمة المرور',
            onPressed: busy
                ? null
                : () => setState(() {
                    if (confirm) {
                      confirmationHidden = !confirmationHidden;
                    } else {
                      hidden = !hidden;
                    }
                  }),
            icon: Icon(
              (confirm ? confirmationHidden : hidden)
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
    validator: (value) => confirm
        ? (value == password.text && value!.isNotEmpty
              ? null
              : 'تأكيد كلمة المرور لا يطابق الكلمة الجديدة')
        : newPasswordError(value ?? ''),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('إعادة تعيين كلمة المرور')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF254678), Color(0xFF3D879A)],
                      ),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          done
                              ? Icons.check_circle_outline_rounded
                              : Icons.lock_reset_rounded,
                          color: Colors.white,
                          size: 40,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          done ? 'تم تحديث كلمة المرور' : 'بداية جديدة لحسابك',
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          done
                              ? 'سجّل دخولك الآن باستخدام كلمة المرور الجديدة.'
                              : 'أدخل رقم هاتف حسابك، ثم اختر كلمة مرور جديدة.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  if (done) ...[
                    Text(
                      normalizePhone(phone.text),
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: brandInk, fontSize: 18),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const ValueKey('reset-return-login'),
                      onPressed: () =>
                          Navigator.pop(context, normalizePhone(phone.text)),
                      icon: const Icon(Icons.login_rounded),
                      label: const Text('العودة لتسجيل الدخول'),
                    ),
                  ] else ...[
                    TextFormField(
                      key: const ValueKey('reset-phone'),
                      controller: phone,
                      enabled: !busy,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      textInputAction: TextInputAction.next,
                      decoration: decoration(
                        'رقم الهاتف المسجل',
                        Icons.phone_outlined,
                      ).copyWith(hintText: '0912345678', errorMaxLines: 2),
                      validator: (v) => validPhone(v ?? '')
                          ? null
                          : 'أدخل رقم هاتف ليبي صحيحًا',
                    ),
                    const SizedBox(height: 16),
                    passwordField(confirm: false),
                    const SizedBox(height: 16),
                    passwordField(confirm: true),
                    const SizedBox(height: 12),
                    const Text(
                      'استخدم 8 أحرف على الأقل. بعد الحفظ، سجّل دخولك بالكلمة الجديدة.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8793A7)),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          error!,
                          style: const TextStyle(color: Color(0xFFB75E57)),
                        ),
                      ),
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const ValueKey('reset-submit'),
                      onPressed: busy ? null : submit,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.all(17),
                      ),
                      child: busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('حفظ كلمة المرور الجديدة'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: busy ? null : () => Navigator.pop(context),
                      child: const Text('رجوع لتسجيل الدخول'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
