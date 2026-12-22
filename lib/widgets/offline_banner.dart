import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/localization/app_localizations.dart';
import '../core/network/connectivity_provider.dart';
import '../core/theme/shiromeda_palette.dart';
import '../providers/locale_provider.dart';

class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider);
    if (isOnline) return const SizedBox.shrink();

    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final palette = context.palette;

    return Material(
      color: palette.warningSoft,
      child: SafeArea(
        bottom: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.divider)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.wifi_off_rounded,
                size: 16,
                color: palette.primaryText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.offlineBanner,
                  style: TextStyle(
                    color: palette.primaryText,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
