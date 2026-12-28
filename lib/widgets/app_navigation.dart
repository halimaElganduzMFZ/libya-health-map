import 'package:flutter/material.dart';

import '../screens/app_shell.dart';
import '../screens/auth_screen.dart';
import 'brand_mark.dart';

Future<void> openAppTab(BuildContext context, int index) async {
  if (index >= 2 &&
      !await requireLogin(
        context,
        reason: index == 2
            ? 'سجّل دخولك لعرض مفضلتك'
            : index == 3
            ? 'سجّل دخولك لمتابعة طلبات مواعيدك'
            : 'سجّل دخولك لفتح حسابك',
      )) {
    return;
  }
  if (!context.mounted) return;
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute<void>(builder: (_) => AppShell(initialIndex: index)),
    (_) => false,
  );
}

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({
    super.key,
    required this.index,
    required this.onSelected,
  });
  final int index;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => NavigationBarTheme(
    data: NavigationBarThemeData(
      height: 72,
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFEDF2FD),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Tajawal',
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? brandBlue
              : const Color(0xFF8793A7),
        ),
      ),
    ),
    child: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: onSelected,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded, color: brandBlue),
          label: 'الرئيسية',
        ),
        NavigationDestination(
          icon: Icon(Icons.search_rounded),
          selectedIcon: Icon(Icons.manage_search_rounded, color: brandBlue),
          label: 'البحث',
        ),
        NavigationDestination(
          icon: Icon(Icons.favorite_border_rounded),
          selectedIcon: Icon(Icons.favorite_rounded, color: brandBlue),
          label: 'المفضلة',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded, color: brandBlue),
          label: 'مواعيدي',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded, color: brandBlue),
          label: 'حسابي',
        ),
      ],
    ),
  );
}
