import 'package:flutter/material.dart';

import '../data/account.dart';
import '../widgets/brand_mark.dart';
import '../widgets/app_navigation.dart';
import 'auth_screen.dart';
import 'start_screen.dart';
import 'advanced_search_screen.dart';
import 'directory_screen.dart';
import 'member_screens.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initialIndex = 0});
  final int initialIndex;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int index;
  int appointmentsRevision = 0;
  @override
  void initState() {
    super.initState();
    index = widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AuthController.instance.restore();
    });
  }

  Future<void> select(int value) async {
    if (value >= 2 &&
        !await requireLogin(
          context,
          reason: value == 2
              ? 'احفظ مرافقك المفضلة لتجدها بسرعة'
              : value == 3
              ? 'تابع طلبات مواعيدك من حسابك'
              : 'سجّل دخولك لإدارة حسابك',
        )) {
      return;
    }
    if (mounted) {
      setState(() {
        index = value;
        if (value == 3) appointmentsRevision++;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: AuthController.instance,
    builder: (context, _) {
      final signed = AuthController.instance.signedIn;
      final selected = !signed && index >= 2 ? 0 : index;
      return Scaffold(
        body: IndexedStack(
          index: selected,
          children: [
            const CategoriesScreen(),
            const AdvancedSearchScreen(embedded: true),
            signed
                ? DirectoryScreen(
                    key: ValueKey(
                      'favorites-${AuthController.instance.user!.id}',
                    ),
                    initialSavedOnly: true,
                    embedded: true,
                  )
                : const SizedBox.shrink(),
            signed
                ? AppointmentsScreen(
                    key: ValueKey(
                      'appointments-${AuthController.instance.user!.id}-$appointmentsRevision',
                    ),
                  )
                : const SizedBox.shrink(),
            signed
                ? MemberAccountScreen(
                    onAppointments: () => select(3),
                    onFavorites: () => select(2),
                    onSignedOut: () => select(0),
                  )
                : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: AppBottomBar(index: selected, onSelected: select),
        floatingActionButton: AuthController.instance.restoring
            ? const SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: brandBlue,
                ),
              )
            : null,
      );
    },
  );
}
