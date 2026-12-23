import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/localization/app_localizations.dart';
import '../../features/settings/widgets/guest_login_prompt.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/shiromeda_bottom_nav.dart';
import '../../widgets/shiromeda_drawer.dart';

final GlobalKey<ScaffoldState> mainShellScaffoldKey =
    GlobalKey<ScaffoldState>();

/// Opens the root [ShiromedaDrawer] whether invoked from an inner tab
/// [Scaffold] or directly inside a test/parent [Scaffold] with a drawer.
void openShiromedaDrawer(BuildContext context) {
  final scaffold = Scaffold.maybeOf(context);
  if (scaffold != null && scaffold.hasDrawer) {
    scaffold.openDrawer();
    return;
  }
  mainShellScaffoldKey.currentState?.openDrawer();
}

class MainShell extends ConsumerWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;

    return Scaffold(
      key: mainShellScaffoldKey,
      drawer: const ShiromedaDrawer(),
      drawerEnableOpenDragGesture: true,
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: ShiromedaBottomNav(
        currentIndex: navigationShell.currentIndex,
        strings: strings,
        onTabSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        onSellPressed: () {
          if (!isAuthenticated) {
            GuestLoginPrompt.show(context, featureName: 'Sell Products');
          } else {
            context.push('/sell');
          }
        },
      ),
    );
  }
}
