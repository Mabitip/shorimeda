import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/settings_providers.dart';
import 'guest_settings_screen.dart';
import 'user_settings_screen.dart';

/// Auth-aware settings entry point that automatically switches between
/// GuestSettingsScreen and UserSettingsScreen whenever auth state changes.
class SettingsRouterScreen extends ConsumerWidget {
  const SettingsRouterScreen({super.key, this.initialSection});

  final String? initialSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    if (!isAuthenticated) {
      return const GuestSettingsScreen();
    }
    return const UserSettingsScreen();
  }
}
