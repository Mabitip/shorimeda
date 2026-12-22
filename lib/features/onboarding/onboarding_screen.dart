import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../widgets/shiromeda_logo.dart';
import '../../widgets/tibeb_pattern.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const _slides = [
    _WelcomeSlide(
      imageAsset: 'assets/images/products/gondar_kemis.jpg',
      accent: 'Authentic Habesha Heritage',
      title: 'Discover Handwoven Ethiopian Fashion',
      description:
          'Shop and rent Habesha Kemis, Gondar & Tigray attire, traditional jewelry, and artisan crafts from verified creators.',
    ),
    _WelcomeSlide(
      imageAsset: 'assets/images/products/raya_kemis.jpg',
      accent: '2 Free Daily Listings',
      title: 'Sell Cultural Pieces Effortlessly',
      description:
          'Every Shiromeda member receives 2 free product posts every calendar day, with Telebirr ETB wallet support.',
    ),
    _WelcomeSlide(
      imageAsset: 'assets/images/products/timket_banner.jpg',
      accent: 'Trusted Marketplace',
      title: 'Clean, Fast & Built for Ethiopia',
      description:
          'Protected accounts, verified wallet payments, and smooth browsing across Ethiopian mobile networks.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _navigateAfterWelcome(String route) async {
    await ref.read(authProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      body: TibebCulturalBackground(
        patternOpacity: 0.055,
        child: SafeArea(
          child: Column(
            children: [
              const TibebWovenStrip(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const ShiromedaLogo(size: 32, wordmarkSize: 20),
                  TextButton(
                    onPressed: () => _navigateAfterWelcome('/home'),
                    child: Text(strings.browseAsGuest),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: palette.divider),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              slide.imageAsset,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.warningSoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            slide.accent,
                            style: TextStyle(
                              color: palette.primaryGreen,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          slide.description,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: palette.secondaryText,
                              ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _slides.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == index ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _currentPage == index
                              ? palette.primaryGreen
                              : palette.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => _navigateAfterWelcome('/register'),
                    child: Text(strings.createAccount),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => _navigateAfterWelcome('/login'),
                    child: Text(strings.login),
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _WelcomeSlide {
  const _WelcomeSlide({
    required this.imageAsset,
    required this.accent,
    required this.title,
    required this.description,
  });

  final String imageAsset;
  final String accent;
  final String title;
  final String description;
}
