import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/shiromeda_palette.dart';
import '../models/advertisement_model.dart';
import '../providers/advertisements_provider.dart';
import 'shiromeda_image.dart';

/// Renders one of the 8 distinct admin-configured advertisement templates.
class AdBannerWidget extends ConsumerStatefulWidget {
  const AdBannerWidget({
    super.key,
    required this.ad,
    this.onDismiss,
  });

  final AdvertisementModel ad;
  final VoidCallback? onDismiss;

  @override
  ConsumerState<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends ConsumerState<AdBannerWidget> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(adTrackerProvider).trackImpressionOnce(widget.ad);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ad = widget.ad;
    final cfg = ad.designConfig;
    final isLightPreset = cfg.presetTheme == 'elegant_white' ||
        cfg.presetTheme == 'modern_minimal' ||
        cfg.presetTheme == 'ethiopian_heritage';
    final bg = palette.isDark && isLightPreset
        ? palette.cardBackground
        : AdDesignConfig.parseColor(cfg.backgroundColor, ShiromedaColors.deepGreen);
    final fg = palette.isDark && isLightPreset
        ? palette.primaryText
        : AdDesignConfig.parseColor(cfg.textColor, Colors.white);
    final btnBg = palette.isDark && isLightPreset
        ? palette.primaryAction
        : AdDesignConfig.parseColor(cfg.buttonColor, ShiromedaColors.ethiopianGold);
    final btnFg = palette.isDark && isLightPreset
        ? Colors.white
        : AdDesignConfig.parseColor(cfg.buttonTextColor, const Color(0xFF1B1B1B));

    Widget content;
    switch (ad.displayStyle) {
      case 'minimal_banner':
        content = _buildMinimalBanner(ad, cfg, btnBg, btnFg);
        break;
      case 'split_card':
        content = _buildSplitCard(ad, cfg, bg, fg, btnBg, btnFg);
        break;
      case 'compact_card':
        content = _buildCompactCard(ad, cfg, bg, fg, btnBg, btnFg);
        break;
      case 'full_campaign_banner':
        content = _buildFullCampaignBanner(ad, cfg, bg, fg, btnBg, btnFg);
        break;
      case 'category_promo':
        content = _buildCategoryPromo(ad, cfg, bg, fg, btnBg, btnFg);
        break;
      case 'product_promo':
        content = _buildProductPromo(ad, cfg, bg, fg, btnBg, btnFg);
        break;
      case 'floating_card':
        content = _buildFloatingCard(ad, cfg, bg, fg, btnBg, btnFg);
        break;
      case 'hero_banner':
      default:
        content = _buildHeroBanner(ad, cfg, bg, fg, btnBg, btnFg);
        break;
    }

    return GestureDetector(
      onTap: () => ref.read(adTrackerProvider).handleAdTap(context, ad),
      child: content,
    );
  }

  Widget _buildHeroBanner(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    return Container(
      height: cfg.bannerHeight,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(color: context.palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ShiromedaImage(
            source: ad.preferredImageUrl,
            fit: BoxFit.cover,
            alignment: cfg.imageAlignment,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  bg.withValues(alpha: (cfg.overlayIntensity + 0.35).clamp(0.35, 0.92)),
                  bg.withValues(alpha: (cfg.overlayIntensity * 0.4).clamp(0.05, 0.55)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: cfg.resolvedCrossAxis,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (cfg.badgeText.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: ShiromedaColors.ethiopianGold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      cfg.badgeText.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B1B1B),
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                Text(
                  ad.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: cfg.resolvedTextAlign,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: fg,
                    height: 1.2,
                  ),
                ),
                if (ad.slogan.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    ad.slogan,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: cfg.resolvedTextAlign,
                    style: TextStyle(
                      fontSize: 12,
                      color: fg.withValues(alpha: 0.9),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    color: btnBg,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ad.buttonText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: btnFg,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 14, color: btnFg),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMinimalBanner(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color btnBg,
    Color btnFg,
  ) {
    return Container(
      height: (cfg.bannerHeight - 16).clamp(116, 220),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(color: context.palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ShiromedaImage(
            source: ad.preferredImageUrl,
            fit: BoxFit.cover,
            alignment: cfg.imageAlignment,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.black.withValues(alpha: cfg.overlayIntensity.clamp(0.3, 0.75)),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        ad.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      if (ad.slogan.isNotEmpty)
                        Text(
                          ad.slogan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: btnBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    ad.buttonText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: btnFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitCard(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    final imageOnLeft = cfg.imagePosition == 'left';
    final textBlock = Expanded(
      flex: 6,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: cfg.resolvedCrossAxis,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (cfg.badgeText.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  cfg.badgeText.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: ShiromedaColors.ethiopianGold,
                  ),
                ),
              ),
            Text(
              ad.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: cfg.resolvedTextAlign,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: fg,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              ad.slogan.isNotEmpty ? ad.slogan : ad.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: cfg.resolvedTextAlign,
              style: TextStyle(
                fontSize: 11.5,
                color: fg.withValues(alpha: 0.78),
                height: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: btnBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                ad.buttonText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: btnFg,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final imageBlock = Expanded(
      flex: 4,
      child: ShiromedaImage(
        source: ad.preferredImageUrl,
        fit: BoxFit.cover,
        alignment: cfg.imageAlignment,
      ),
    );

    return Container(
      constraints: BoxConstraints(minHeight: (cfg.bannerHeight - 24).clamp(130, 190)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(color: context.palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: imageOnLeft ? [imageBlock, textBlock] : [textBlock, imageBlock],
        ),
      ),
    );
  }

  Widget _buildCompactCard(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(color: context.palette.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 72,
              height: 62,
              child: ShiromedaImage(
                source: ad.preferredImageUrl,
                fit: BoxFit.cover,
                alignment: cfg.imageAlignment,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ad.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                if (ad.slogan.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    ad.slogan,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: fg.withValues(alpha: 0.78),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: btnBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              ad.buttonText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: btnFg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullCampaignBanner(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    return Container(
      constraints: BoxConstraints(minHeight: cfg.bannerHeight.clamp(150, 220)),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(color: context.palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ShiromedaImage(
              source: ad.preferredImageUrl,
              fit: BoxFit.cover,
              alignment: cfg.imageAlignment,
            ),
          ),
          Positioned.fill(
            child: ColoredBox(
              color: bg.withValues(alpha: cfg.overlayIntensity.clamp(0.42, 0.85)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: cfg.resolvedCrossAxis,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cfg.badgeText.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      cfg.badgeText.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: ShiromedaColors.ethiopianGold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                Text(
                  ad.title,
                  textAlign: cfg.resolvedTextAlign,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: fg,
                    height: 1.2,
                  ),
                ),
                if (ad.slogan.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    ad.slogan,
                    textAlign: cfg.resolvedTextAlign,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: fg.withValues(alpha: 0.9),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: btnBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    ad.buttonText,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: btnFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPromo(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(
          color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.5),
          width: 1.4,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 76,
              height: 76,
              child: ShiromedaImage(
                source: ad.preferredImageUrl,
                fit: BoxFit.cover,
                alignment: cfg.imageAlignment,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_offer_outlined,
                      size: 12,
                      color: ShiromedaColors.ethiopianGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      (cfg.badgeText.isNotEmpty ? cfg.badgeText : 'CATEGORY SPOTLIGHT')
                          .toUpperCase(),
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: ShiromedaColors.ethiopianGold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  ad.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                if (ad.slogan.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    ad.slogan,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: fg.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: btnBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              ad.buttonText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: btnFg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductPromo(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(cfg.borderRadius),
        border: Border.all(color: context.palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 112,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ShiromedaImage(
                    source: ad.preferredImageUrl,
                    fit: BoxFit.cover,
                    alignment: cfg.imageAlignment,
                  ),
                  if (cfg.priceText.isNotEmpty)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: ShiromedaColors.deepGreen,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          cfg.priceText,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (cfg.badgeText.isNotEmpty ? cfg.badgeText : 'FEATURED ITEM')
                              .toUpperCase(),
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: ShiromedaColors.ethiopianGold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          ad.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          ad.slogan.isNotEmpty ? ad.slogan : ad.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: fg.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          cfg.priceText.isNotEmpty ? cfg.priceText : 'Verified Artisan',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ShiromedaColors.ethiopianGold,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: btnBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            ad.buttonText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: btnFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingCard(
    AdvertisementModel ad,
    AdDesignConfig cfg,
    Color bg,
    Color fg,
    Color btnBg,
    Color btnFg,
  ) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(cfg.borderRadius.clamp(10, 20)),
      color: bg,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cfg.borderRadius.clamp(10, 20)),
          border: Border.all(color: ShiromedaColors.ethiopianGold.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 40,
                height: 40,
                child: ShiromedaImage(
                  source: ad.preferredImageUrl,
                  fit: BoxFit.cover,
                  alignment: cfg.imageAlignment,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ad.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  if (ad.slogan.isNotEmpty)
                    Text(
                      ad.slogan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: fg.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: btnBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                ad.buttonText,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: btnFg,
                ),
              ),
            ),
            if (widget.onDismiss != null)
              IconButton(
                onPressed: widget.onDismiss,
                icon: Icon(Icons.close_rounded, size: 16, color: fg.withValues(alpha: 0.75)),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
          ],
        ),
      ),
    );
  }
}

/// Fetches active ads for a placement and renders a single card or swipeable auto-rotating carousel.
class AdPlacementSlot extends ConsumerStatefulWidget {
  const AdPlacementSlot({
    super.key,
    required this.placement,
    this.audience,
    this.category,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 8),
    this.fallbackWidget,
  });

  final String placement;
  final String? audience;
  final String? category;
  final EdgeInsetsGeometry padding;
  final Widget? fallbackWidget;

  @override
  ConsumerState<AdPlacementSlot> createState() => _AdPlacementSlotState();
}

class _AdPlacementSlotState extends ConsumerState<AdPlacementSlot> {
  final PageController _pageController = PageController();
  Timer? _autoRotateTimer;
  int _currentIndex = 0;
  int _lastCount = 0;
  int _lastIntervalSec = 0;

  void _ensureAutoRotate(int count, int intervalSec) {
    if (_lastCount == count && _lastIntervalSec == intervalSec) return;
    _lastCount = count;
    _lastIntervalSec = intervalSec;
    _autoRotateTimer?.cancel();
    if (count <= 1) return;
    _autoRotateTimer = Timer.periodic(Duration(seconds: intervalSec), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_currentIndex + 1) % count;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoRotateTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncAds = ref.watch(
      activeAdsProvider(
        AdPlacementQuery(
          placement: widget.placement,
          audience: widget.audience,
          category: widget.category,
        ),
      ),
    );

    return asyncAds.when(
      loading: () => widget.fallbackWidget ?? const SizedBox.shrink(),
      error: (_, _) => widget.fallbackWidget ?? const SizedBox.shrink(),
      data: (resp) {
        final ads = resp.items
            .where((a) => !ref.read(adTrackerProvider).isDismissed(a.id))
            .toList();
        if (ads.isEmpty) {
          return widget.fallbackWidget ?? const SizedBox.shrink();
        }

        if (ads.length == 1) {
          return Padding(
            padding: widget.padding,
            child: AdBannerWidget(
              ad: ads.first,
              onDismiss: ads.first.displayStyle == 'floating_card'
                  ? () {
                      ref.read(adTrackerProvider).dismissFloating(ads.first.id);
                      setState(() {});
                    }
                  : null,
            ),
          );
        }

        _ensureAutoRotate(ads.length, resp.rotationIntervalSeconds);
        final carouselHeight = ads.first.designConfig.bannerHeight.clamp(140.0, 230.0);

        return Padding(
          padding: widget.padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: carouselHeight,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: ads.length,
                  onPageChanged: (idx) => setState(() => _currentIndex = idx),
                  itemBuilder: (_, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: AdBannerWidget(ad: ads[index]),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  ads.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: _currentIndex == i ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _currentIndex == i
                          ? context.palette.primaryGreen
                          : context.palette.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
