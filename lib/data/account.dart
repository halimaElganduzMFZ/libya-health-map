import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'directory.dart';
import 'appointment_reminders.dart';

typedef AccountTransport = Future<dynamic> Function(
  String method,
  String path,
  Map<String, dynamic>? body,
  String? token,
);

class AccountException implements Exception {
  const AccountException(this.code);
  final String code;
  String get message => switch (code) {
    'session_full' =>
      'نعتذر، اكتمل عدد الحالات لهذه الفترة. اختر فترة أو يومًا آخر.',
    'booking_not_open' => 'لم يفتح المرفق الحجز لهذه الفترة بعد.',
    'choose_schedule' => 'حدّث جدول الأطباء واختر فترة الحضور من جديد.',
    'outside_shift' =>
      'ساعة الحضور خارج فترة عمل الطبيب. اختر ساعة ضمن الفترة المعروضة.',
    'cancellation_closed' => 'حل وقت الحضور؛ لم يعد إلغاء الموعد متاحًا.',
    'forbidden' => 'هذه العملية غير متاحة لصلاحيات حسابك.',
    'facility_has_active_bookings' =>
      'للمرفق حجوزات مستقبلية قائمة؛ عالجها قبل إيقافه.',
    'booking_not_confirmed' => 'يصبح السداد متاحًا بعد تثبيت الموعد من المرفق.',
    'review_closed' => 'مضى وقت الحضور؛ لم تعد مراجعة هذا الطلب متاحة.',
    'payment_window_closed' => 'مضى وقت الحضور؛ تواصل مع المرفق بشأن السداد.',
    'booking_not_active' => 'حالة الموعد لا تسمح بهذه العملية.',
    'payments_not_configured' => 'لم يفعّل المرفق بيانات السداد بعد.',
    'payment_reference_used' => 'مرجع التحويل مسجل بالفعل؛ راجع المرفق.',
    'payment_under_review' => 'التحويل قيد المراجعة، انتظر تحقق المرفق.',
    'refund_required' => 'تواصل مع المرفق لمراجعة التحويل قبل الإلغاء واسترداد المبلغ عند استحقاقه.',
    'capacity_below_bookings' =>
      'العدد الجديد أقل من الحجوزات القائمة. راجع الحجوزات أولًا.',
    'schedule_has_bookings' =>
      'لهذه الفترة حجوزات قائمة؛ راجعها قبل تغيير اليوم أو الوقت.',
    'legacy_booking_needs_rebooking' => 'هذا الطلب من النسخة القديمة؛ يلزم إعادة طلبه من الجدول الحالي ليحصل على رقم طابور.',
    'invalid_input' => 'راجع الحقول المطلوبة وصحة القيم المدخلة.',
    'invalid_credentials' => 'رقم الهاتف أو كلمة المرور غير صحيحة.',
    'phone_already_registered' => 'هذا الرقم مسجل بالفعل. جرّب تسجيل الدخول.',
    'invalid_phone' => 'أدخل رقم هاتف ليبي صحيحًا مثل 0912345678.',
    'invalid_password' => 'استخدم كلمة مرور من 8 أحرف على الأقل.',
    'password_confirmation_mismatch' =>
      'تأكيد كلمة المرور لا يطابق الكلمة الجديدة.',
    'password_reset_unavailable' => 'تعذر إعادة التعيين لهذا الرقم. راجع الرقم المسجل أو تواصل مع مدير النظام.',
    'invalid_name' => 'أدخل اسمك بشكل صحيح.',
    'too_many_attempts' => 'محاولات كثيرة. انتظر 15 دقيقة ثم حاول مجددًا.',
    'session_expired' ||
    'login_required' => 'انتهت الجلسة، سجّل دخولك مرة أخرى.',
    'invalid_arrival' => 'اختر موعدًا في المستقبل خلال 90 يومًا.',
    'duplicate_request' => 'لديك طلب محفوظ لهذا الطبيب في الوقت نفسه.',
    'appointment_limit' =>
      'لديك 10 طلبات قيد الانتظار. راجع طلباتك قبل إضافة موعد آخر.',
    'invalid_doctor' => 'لا تتوفر بيانات منشورة لهذا الطبيب في المرفق.',
    'accounts_unavailable' ||
    'not_found' => 'خدمة الحسابات والمواعيد قيد التهيئة. حاول لاحقًا.',
    _ => 'تعذّر إتمام العملية. تحقق من الإنترنت وحاول مجددًا.',
  };
}

String normalizePhone(String value) {
  const arabic = '٠١٢٣٤٥٦٧٨٩', persian = '۰۱۲۳۴۵۶۷۸۹';
  for (var i = 0; i < 10; i++) {
    value = value.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
  }
  value = value.replaceAll(RegExp(r'[\s()\-]'), '');
  if (value.startsWith('00218')) value = '+218${value.substring(5)}';
  if (RegExp(r'^09\d{8}$').hasMatch(value)) value = '+218${value.substring(1)}';
  if (RegExp(r'^2189\d{8}$').hasMatch(value)) value = '+$value';
  return value;
}

bool validPhone(String value) =>
    RegExp(r'^\+2189\d{8}$').hasMatch(normalizePhone(value));

String? newPasswordError(String value) {
  if (value.runes.length < 8 || value.trim().isEmpty) {
    return 'استخدم 8 أحرف على الأقل';
  }
  if (utf8.encode(value).length > 72) {
    return 'كلمة المرور طويلة جدًا؛ استخدم كلمة أقصر';
  }
  return null;
}

class AppUser {
  const AppUser(this.id, this.name, this.phone, {this.roleId = 3});
  final int roleId;
  final int id;
  final String name, phone;
  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    (json['id'] as num).toInt(),
    json['full_name'] as String,
    json['phone'] as String,
    roleId: (json['role_id'] as num?)?.toInt() ?? 3,
  );
}

class AuthController extends ChangeNotifier {
  AuthController({AccountTransport? transport, this.useStorage = true})
    : transport = transport ?? httpTransport;
  static AuthController instance = AuthController();
  final AccountTransport transport;
  final bool useStorage;
  static const storage = MethodChannel('ly.libyahealth/session');
  AppUser? user;
  String? token;
  bool restoring = false;
  Future<void>? _restoration;
  bool get signedIn => user != null;
  Set<int> get favoriteIds => DirectoryRepository.favoriteIds;
  Future<void> restore() => _restoration ??= _restore();
  Future<void> _restore() async {
    if (!useStorage) return;
    restoring = true;
    notifyListeners();
    try {
      token = await storage
          .invokeMethod<String>('read')
          .timeout(const Duration(seconds: 3));
      if (token != null) {
        user = AppUser.fromJson(
          await request('GET', '/me') as Map<String, dynamic>,
        );
        await refreshFavorites();
      }
    } on AccountException catch (e) {
      if (e.code == 'session_expired' || e.code == 'login_required') {
        await clear();
      } else {
        _restoration = null;
      }
    } on MissingPluginException {
      /* Widget tests and unsupported platforms have no saved session. */
    } catch (_) {
      /* Public browsing remains available during network errors. */
      _restoration = null;
    } finally {
      restoring = false;
      notifyListeners();
    }
  }

  static Future<dynamic> httpTransport(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? token,
  ) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final base = DirectoryRepository.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final req = await client
          .openUrl(method, Uri.parse('$base$path'))
          .timeout(const Duration(seconds: 15));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final response = await req.close().timeout(const Duration(seconds: 20));
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      final json = jsonDecode(text) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AccountException(json['error'] as String? ?? 'network');
      }
      return json['data'];
    } on AccountException {
      rethrow;
    } catch (_) {
      throw const AccountException('network');
    } finally {
      client.close(force: true);
    }
  }

  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      return await transport(method, path, body, token);
    } on AccountException catch (e) {
      if (e.code == 'session_expired' || e.code == 'login_required') {
        await clear();
      }
      rethrow;
    }
  }

  Future<void> resetPassword({
    required String phone,
    required String newPassword,
    required String confirmation,
  }) async {
    final normalized = normalizePhone(phone);
    if (!validPhone(normalized)) throw const AccountException('invalid_phone');
    if (newPasswordError(newPassword) != null) {
      throw const AccountException('invalid_password');
    }
    if (newPassword != confirmation) {
      throw const AccountException('password_confirmation_mismatch');
    }
    final result = await transport('POST', '/auth/reset-password', {
      'phone': normalized,
      'new_password': newPassword,
      'password_confirmation': confirmation,
    }, null);
    if (result is! Map || result['password_reset'] != true) {
      throw const AccountException('network');
    }
    if (user?.phone == normalized) await clear();
  }

  Future<void> authenticate({
    required String phone,
    required String password,
    String? name,
  }) async {
    final json = await transport(
      'POST',
      name == null ? '/auth/login' : '/auth/register',
      {
        'phone': normalizePhone(phone),
        'password': password,
        if (name != null) 'full_name': name.trim(),
      },
      null,
    ) as Map<String, dynamic>;
    if (useStorage) await AppointmentReminders.clear();
    token = json['token'] as String;
    user = AppUser.fromJson(json['user'] as Map<String, dynamic>);
    DirectoryRepository.favoriteIds.clear();
    if (useStorage) {
      try {
        await storage
            .invokeMethod<void>('write', token)
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        /* Session still works for this app run. */
      }
    }
    try {
      await refreshFavorites();
    } catch (_) {
      notifyListeners();
    }
    notifyListeners();
  }

  Future<void> refreshFavorites() async {
    final ids = await request('GET', '/me/favorites') as List;
    DirectoryRepository.favoriteIds
      ..clear()
      ..addAll(ids.map((id) => (id as num).toInt()));
    notifyListeners();
  }

  Future<void> toggleFavorite(int id) async {
    final saved = DirectoryRepository.favoriteIds.contains(id);
    await request(saved ? 'DELETE' : 'PUT', '/me/favorites/$id');
    saved
        ? DirectoryRepository.favoriteIds.remove(id)
        : DirectoryRepository.favoriteIds.add(id);
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await request('POST', '/auth/logout');
    } finally {
      await clear();
    }
  }

  Future<void> clear() async {
    if (useStorage) await AppointmentReminders.clear();
    token = null;
    user = null;
    DirectoryRepository.favoriteIds.clear();
    if (useStorage) {
      try {
        await storage
            .invokeMethod<void>('delete')
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    notifyListeners();
  }
}
