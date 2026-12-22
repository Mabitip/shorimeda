import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/localization/app_localizations.dart';
import '../../features/settings/widgets/guest_login_prompt.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/shiromeda_bottom_nav.dart';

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
