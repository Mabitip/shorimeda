import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/shiromeda_colors.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../widgets/shiromeda_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeIn;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeIn = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await ref.read(authProvider.notifier).bootstrapSession();
    if (!mounted) return;
    final auth = ref.read(authProvider);
    switch (auth.status) {
      case AuthStatus.authenticated:
        context.go('/home');
      case AuthStatus.sessionExpired:
        context.go('/login');
      case AuthStatus.unauthenticated:
      case AuthStatus.unknown:
        context.go('/onboarding');
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeLang = ref.watch(localeProvider);
    final strings = AppStrings(activeLang);
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              FadeTransition(
                opacity: _fadeIn,
                child: ScaleTransition(
                  scale: _scale,
                  child: Column(
                    children: [
                      const ShiromedaLogo(
                        size: 96,
                        showWordmark: false,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Shiromeda',
                        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? ShiromedaColors.white
                                  : palette.primaryGreen,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.appSubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: palette.primaryText,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: 40,
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: palette.goldAccent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings.splashTagline,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(flex: 3),
              AnimatedBuilder(
                animation: _animController,
                builder: (_, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: _animController.value,
                    minHeight: 3.5,
                    backgroundColor: palette.divider,
                    valueColor: AlwaysStoppedAnimation<Color>(palette.primaryGreen),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Ethiopian Cultural Fashion Marketplace',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
