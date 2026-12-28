import 'package:flutter/material.dart';

import '../data/account.dart';
import '../widgets/brand_mark.dart';
import 'password_reset_screen.dart';

Future<bool> requireLogin(
  BuildContext context, {
  String reason = 'سجّل دخولك للمتابعة',
}) async {
  final auth = AuthController.instance;
  await auth.restore();
  if (auth.signedIn) return true;
  if (!context.mounted) return false;
  await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => AuthScreen(reason: reason)),
  );
  return auth.signedIn;
}

final _pendingFavorites = <int>{};
Future<void> toggleSavedFacility(BuildContext context, int id) async {
  if (!_pendingFavorites.add(id)) return;
  try {
    if (!await requireLogin(
      context,
      reason: 'سجّل دخولك لحفظ المرفق في مفضلتك',
    )) {
      return;
    }
    await AuthController.instance.toggleFavorite(id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            DirectoryFavorites.contains(id)
                ? 'أُضيف المرفق إلى مفضلتك'
                : 'أُزيل المرفق من المفضلة',
          ),
        ),
      );
    }
  } on AccountException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  } finally {
    _pendingFavorites.remove(id);
  }
}

// Shared account favorites are exposed through the directory repository.
class DirectoryFavorites {
  static bool contains(int id) =>
      AuthController.instance.favoriteIds.contains(id);
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.reason = 'كل اختياراتك في مكان واحد'});
  final String reason;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(),
      phone = TextEditingController(),
      password = TextEditingController();
  bool registering = false, hidden = true, busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    password.dispose();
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
      await AuthController.instance.authenticate(
        phone: phone.text,
        password: password.text,
        name: registering ? name.text : null,
      );
      if (mounted) Navigator.pop(context, true);
    } on AccountException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر الاتصال. حاول مجددًا.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openPasswordReset() async {
    FocusScope.of(context).unfocus();
    final updatedPhone = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => PasswordResetScreen(initialPhone: phone.text),
      ),
    );
    if (!mounted || updatedPhone == null) return;
    setState(() {
      phone.text = updatedPhone;
      password.clear();
      error = null;
    });
  }

  InputDecoration field(String label, IconData icon) => InputDecoration(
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
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('حسابك في Libya Health')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              children: [
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: BrandMark(size: 44),
                ),
                const SizedBox(height: 20),
                Text(
                  registering ? 'أهلًا بك في دليلك الصحي' : 'يسعدنا رجوعك',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.reason,
                  style: const TextStyle(
                    color: Color(0xFF8793A7),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('تسجيل الدخول')),
                    ButtonSegment(value: true, label: Text('حساب جديد')),
                  ],
                  selected: {registering},
                  onSelectionChanged: busy
                      ? null
                      : (v) => setState(() {
                          registering = v.single;
                          error = null;
                        }),
                ),
                const SizedBox(height: 24),
                if (registering) ...[
                  TextFormField(
                    key: const ValueKey('auth-name'),
                    controller: name,
                    decoration: field(
                      'الاسم الكامل',
                      Icons.person_outline_rounded,
                    ),
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    validator: (v) => v == null || v.trim().length < 2
                        ? 'أدخل اسمك الكامل'
                        : null,
                  ),
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  key: const ValueKey('auth-phone'),
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: field(
                    'رقم الهاتف',
                    Icons.phone_outlined,
                  ).copyWith(hintText: '0912345678'),
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: (v) =>
                      validPhone(v ?? '') ? null : 'أدخل رقم هاتف ليبي صحيحًا',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('auth-password'),
                  controller: password,
                  obscureText: hidden,
                  decoration: field('كلمة المرور', Icons.lock_outline_rounded)
                      .copyWith(
                        suffixIcon: IconButton(
                          tooltip: hidden
                              ? 'إظهار كلمة المرور'
                              : 'إخفاء كلمة المرور',
                          onPressed: () => setState(() => hidden = !hidden),
                          icon: Icon(
                            hidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                  autofillHints: [
                    registering
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  onFieldSubmitted: (_) => submit(),
                  validator: (v) => v == null || v.length < 8
                      ? 'استخدم 8 أحرف على الأقل'
                      : null,
                ),
                if (!registering)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      key: const ValueKey('auth-forgot-password'),
                      onPressed: busy ? null : openPasswordReset,
                      icon: const Icon(Icons.lock_reset_rounded, size: 19),
                      label: const Text('نسيت كلمة المرور؟'),
                    ),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'الدخول برقم الهاتف وكلمة المرور. لا نطلب بياناتك الطبية لإنشاء الحساب.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8793A7)),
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
                  onPressed: busy ? null : submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.all(17),
                  ),
                  child: busy
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          registering
                              ? 'إنشاء الحساب والمتابعة'
                              : 'دخول ومتابعة',
                        ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(context, false),
                  child: const Text('متابعة التصفح كزائر'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
