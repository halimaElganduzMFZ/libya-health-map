import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libya_health/data/account.dart';
import 'package:libya_health/data/directory.dart';
import 'package:libya_health/main.dart';
import 'package:libya_health/screens/auth_screen.dart';
import 'package:libya_health/screens/password_reset_screen.dart';
import 'management_v7_test.dart' as preview;

void main() {
  setUpAll(() async {
    if (!const bool.fromEnvironment('CAPTURE_MANAGEMENT')) return;
    final fonts = FontLoader('Tajawal');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Tajawal-$weight.ttf'));
    }
    await fonts.load();
    final icons = FontLoader('MaterialIcons');
    icons.addFont(Future.value(ByteData.sublistView(await File(
        'C:/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes())));
    await icons.load();
  });
  late AuthController previous;
  setUp(() {
    previous = AuthController.instance;
  });
  tearDown(() {
    AuthController.instance.dispose();
    AuthController.instance = previous;
    DirectoryRepository.favoriteIds.clear();
  });

  Future<void> fill(
    WidgetTester tester, {
    String confirm = 'FixtureNew123',
  }) async {
    await tester.enterText(
      find.byKey(const ValueKey('reset-phone')),
      '٠٩١٢٣٤٥٦٧٨',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reset-password')),
      'FixtureNew123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reset-confirmation')),
      confirm,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('reset-submit')),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reset-submit')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'login recovery prefills phone, saves without signing in and returns to login',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Map<String, dynamic>? payload;
      final previewKey = GlobalKey();
      AuthController.instance = AuthController(
        useStorage: false,
        transport: (method, path, body, token) async {
          expect(method, 'POST');
          expect(path, '/auth/reset-password');
          expect(token, isNull);
          payload = body;
          return {'password_reset': true, 'sign_in_required': true};
        },
      );
      await tester.pumpWidget(
        RepaintBoundary(key: previewKey,
            child: const LibyaHealthApp(initialScreen: AuthScreen())),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('auth-phone')),
        '0912345678',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'OldFixture123',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('auth-forgot-password')),
      );
      await preview.capture(tester, previewKey, 'v8.1-login');
      await tester.tap(find.byKey(const ValueKey('auth-forgot-password')));
      await tester.pumpAndSettle();
      await preview.capture(tester, previewKey, 'v8.1-password-reset');
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('reset-phone')))
            .controller!
            .text,
        '0912345678',
      );
      await fill(tester);
      expect(payload, {
        'phone': '+218912345678',
        'new_password': 'FixtureNew123',
        'password_confirmation': 'FixtureNew123',
      });
      expect(find.text('تم تحديث كلمة المرور'), findsOneWidget);
      await preview.capture(tester, previewKey, 'v8.1-password-reset-success');
      expect(AuthController.instance.signedIn, isFalse);
      await tester.tap(find.byKey(const ValueKey('reset-return-login')));
      await tester.pumpAndSettle();
      expect(find.text('يسعدنا رجوعك'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('auth-password')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('auth-phone')))
            .controller!
            .text,
        '+218912345678',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('mismatched confirmation prevents submission on small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var calls = 0;
    AuthController.instance = AuthController(
      useStorage: false,
      transport: (_, _, _, _) async {
        calls++;
        return {};
      },
    );
    await tester.pumpWidget(
      const LibyaHealthApp(initialScreen: PasswordResetScreen()),
    );
    await tester.pumpAndSettle();
    await fill(tester, confirm: 'DifferentFixture');
    expect(calls, 0);
    expect(
      find.text('تأكيد كلمة المرور لا يطابق الكلمة الجديدة'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unavailable account displays server error and keeps form editable',
    (tester) async {
      AuthController.instance = AuthController(
        useStorage: false,
        transport: (_, _, _, _) async {
          throw const AccountException('password_reset_unavailable');
        },
      );
      await tester.pumpWidget(
        const LibyaHealthApp(initialScreen: PasswordResetScreen()),
      );
      await tester.pumpAndSettle();
      await fill(tester);
      expect(
        find.text(const AccountException('password_reset_unavailable').message),
        findsOneWidget,
      );
      expect(find.text('تم تحديث كلمة المرور'), findsNothing);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('reset-phone')))
            .enabled,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('repeated taps send one request while save is pending', (
    tester,
  ) async {
    final pending = Completer<dynamic>();
    var calls = 0;
    AuthController.instance = AuthController(
      useStorage: false,
      transport: (_, _, _, _) {
        calls++;
        return pending.future;
      },
    );
    await tester.pumpWidget(
      const LibyaHealthApp(initialScreen: PasswordResetScreen()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reset-phone')),
      '0912345678',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reset-password')),
      'FixtureNew123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('reset-confirmation')),
      'FixtureNew123',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('reset-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reset-submit')));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('reset-submit')))
          .onPressed,
      isNull,
    );
    expect(calls, 1);
    pending.complete({'password_reset': true});
    await tester.pumpAndSettle();
    expect(find.text('تم تحديث كلمة المرور'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'reset clears current account session without authenticating a new one',
    () async {
      AuthController.instance = AuthController(
        useStorage: false,
        transport: (_, _, _, token) async {
          expect(token, isNull);
          return {'password_reset': true};
        },
      );
      AuthController.instance.user = const AppUser(
        1,
        'مستخدم اختبار',
        '+218912345678',
      );
      AuthController.instance.token = 'fixture-session';
      DirectoryRepository.favoriteIds.add(1001);
      await AuthController.instance.resetPassword(
        phone: '0912345678',
        newPassword: 'FixtureNew123',
        confirmation: 'FixtureNew123',
      );
      expect(AuthController.instance.user, isNull);
      expect(AuthController.instance.token, isNull);
      expect(DirectoryRepository.favoriteIds, isEmpty);
    },
  );

  test(
    'new password validation accepts Arabic and enforces server byte limit',
    () {
      AuthController.instance = AuthController(useStorage: false);
      expect(newPasswordError('كلمةسرجديدة'), isNull);
      expect(newPasswordError('1234567'), isNotNull);
      expect(newPasswordError('        '), isNotNull);
      expect(newPasswordError(List.filled(40, 'س').join()), isNotNull);
    },
  );
}

