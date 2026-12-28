import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/launch_screen.dart';
import 'screens/app_shell.dart';
import 'data/appointment_reminders.dart';

final appNavigator = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  AppointmentReminders.listen();
  AppointmentReminders.onOpenAppointments = () {
    appNavigator.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AppShell(initialIndex: 3)),
      (_) => false,
    );
  };
  final tab = await AppointmentReminders.launchTab();
  runApp(
    LibyaHealthApp(
      navigatorKey: appNavigator,
      initialScreen: tab == 3 ? const AppShell(initialIndex: 3) : null,
    ),
  );
}

class LibyaHealthApp extends StatelessWidget {
  const LibyaHealthApp({super.key, this.initialScreen, this.navigatorKey});
  final Widget? initialScreen;
  final GlobalKey<NavigatorState>? navigatorKey;
  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigatorKey,
    debugShowCheckedModeBanner: false,
    title: 'Libya Health',
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Tajawal',
      scaffoldBackgroundColor: const Color(0xFFF7F9FD),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5279CF)),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(
          fontSize: 14,
          height: 1.5,
          color: Color(0xFF26334A),
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          height: 1.5,
          color: Color(0xFF8793A7),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF7F9FD),
        foregroundColor: Color(0xFF26334A),
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Tajawal',
          fontWeight: FontWeight.w700,
          fontSize: 18,
          color: Color(0xFF26334A),
        ),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
    ),
    builder: (context, child) {
      // Android may send a warm-up frame before a display size is available.
      if (MediaQuery.sizeOf(context).isEmpty) return const SizedBox.shrink();
      return Directionality(textDirection: TextDirection.rtl, child: child!);
    },
    home: initialScreen ?? const StartScreen(),
  );
}
