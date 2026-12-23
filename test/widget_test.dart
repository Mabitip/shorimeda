import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiromeda/core/localization/app_localizations.dart';
import 'package:shiromeda/core/theme/shiromeda_palette.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/features/products/models/product_location_model.dart';
import 'package:shiromeda/features/products/models/product_stats_model.dart';
import 'package:shiromeda/features/products/widgets/delete_confirmation_dialog.dart';
import 'package:shiromeda/features/products/widgets/product_card.dart';
import 'package:shiromeda/features/products/widgets/product_status_badge.dart';
import 'package:shiromeda/features/products/widgets/sold_out_confirmation_dialog.dart';
import 'package:shiromeda/models/advertisement_model.dart';
import 'package:shiromeda/models/chat_models.dart';
import 'package:shiromeda/models/notification_model.dart';
import 'package:shiromeda/models/product_model.dart';
import 'package:shiromeda/models/user_settings_model.dart';
import 'package:shiromeda/models/wallet_model.dart';
import 'package:shiromeda/providers/advertisements_provider.dart';
import 'package:shiromeda/repositories/advertisement_repository.dart';
import 'package:shiromeda/widgets/ad_banner_widget.dart';
import 'package:shiromeda/widgets/app_components.dart';
import 'package:shiromeda/widgets/product_card.dart';
import 'package:shiromeda/widgets/shiromeda_bottom_nav.dart';
import 'package:shiromeda/widgets/shiromeda_logo.dart';
import 'package:shiromeda/widgets/tibeb_mode_selector.dart';

class _NoopAdRepo implements AdvertisementRepository {
  @override
  ActiveAdsResponse? getCachedAds({
    String? placement,
    String? audience,
    String? category,
  }) =>
      null;

  @override
  Future<ActiveAdsResponse> fetchActiveAds({
    String? placement,
    String? audience,
    String? location,
    String? category,
    int limit = 6,
  }) async =>
      const ActiveAdsResponse(items: []);

  @override
  Future<void> recordImpression({
    required String advertisementId,
    required String sessionId,
    required String placement,
  }) async {}

  @override
  Future<String?> recordClick({
    required String advertisementId,
    required String sessionId,
    required String placement,
  }) async =>
      null;
}

void main() {
  testWidgets('ProductCard displays title, ETB price, Rent badge, and wishlist',
      (tester) async {
    var tapped = false;
    var wishlisted = false;

    const product = ProductModel(
      id: 'kemis-1',
      title: 'Handwoven Raya Habesha Kemis',
      description: 'Traditional handwoven cotton dress.',
      price: 1500,
      listingType: ListingType.rent,
      rentPeriod: 'day',
      category: 'Habesha Kemis',
      location: 'Addis Ababa',
      rating: 4.9,
      seller: ProductSeller(id: 's1', fullName: 'Hanna Tadesse'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 310,
            child: ProductCard(
              product: product,
              onTap: () => tapped = true,
              onWishlistTap: () => wishlisted = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Handwoven Raya Habesha Kemis'), findsOneWidget);
    expect(find.text('1,500 ETB / day'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Hanna Tadesse'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_border));
    expect(wishlisted, isTrue);

    await tester.tap(find.text('Handwoven Raya Habesha Kemis'));
    expect(tapped, isTrue);
  });

  test('ProductLocationModel preserves privacy and formats Ethiopian locations', () {
    const loc = ProductLocationModel(
      region: 'Addis Ababa',
      city: 'Addis Ababa',
      subCity: 'Bole',
      latitude: 9.0054,
      longitude: 38.7636,
      exposeExactCoordinates: false,
    );

    expect(loc.publicDisplay, 'Addis Ababa, Bole, Ethiopia');
    expect(loc.shortDisplay, 'Addis Ababa, Bole');
    final publicJson = loc.toJson(includePrivateCoordinates: false);
    expect(publicJson.containsKey('latitude'), isFalse);
    expect(publicJson.containsKey('longitude'), isFalse);
    expect(EthiopiaRegionModel.ethiopianRegions.length, 13);
  });

  test('ProductModel & ProductStatsModel support full statuses and stock quantity', () {
    final soldProduct = ProductModel.fromJson(const {
      'id': 'p-sold',
      'title': 'Gondar Kemis',
      'description': 'Traditional dress',
      'price': 5500,
      'category': 'Habesha Kemis',
      'location': 'Gondar',
      'status': 'sold_out',
      'quantity': 5,
      'brand': 'Shiromeda Atelier',
      'material': 'Shemma Cotton',
    });

    expect(soldProduct.status, ProductStatus.sold);
    expect(soldProduct.isSoldOut, isTrue);
    expect(soldProduct.canPurchaseOrContact, isFalse);
    expect(soldProduct.brand, 'Shiromeda Atelier');
    expect(soldProduct.material, 'Shemma Cotton');
    expect(soldProduct.quantity, 5);

    final stats = ProductStatsModel.fromProducts([
      soldProduct,
      const ProductModel(
        id: 'p-active',
        title: 'Netela',
        description: 'Cotton shawl',
        price: 1200,
        category: 'Netela',
        location: 'Addis Ababa',
        status: ProductStatus.active,
      ),
      const ProductModel(
        id: 'p-rejected',
        title: 'Item',
        description: 'Desc',
        price: 900,
        category: 'Jewelry',
        location: 'Hawassa',
        status: ProductStatus.rejected,
        rejectionReason: 'Blurry photo',
      ),
    ]);

    expect(stats.totalProducts, 3);
    expect(stats.soldOutProducts, 1);
    expect(stats.activeProducts, 1);
    expect(stats.rejectedProducts, 1);
  });

  testWidgets('SellerProductCard displays metrics and triggers actions',
      (tester) async {
    var soldTapped = false;
    var deleteTapped = false;

    const activeProduct = ProductModel(
      id: 'p1',
      title: 'Timket Gold Kemis',
      description: 'Handwoven',
      price: 6800,
      category: 'Habesha Kemis',
      location: 'Addis Ababa, Bole',
      status: ProductStatus.active,
      quantity: 3,
      trackQuantity: true,
      viewsCount: 24,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SellerProductCard(
              product: activeProduct,
              onView: () {},
              onEdit: () {},
              onDelete: () => deleteTapped = true,
              onShare: () {},
              onMarkSoldOut: () => soldTapped = true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Timket Gold Kemis'), findsOneWidget);
    expect(find.text('6,800 ETB'), findsOneWidget);
    expect(find.text('Available quantity: 3'), findsOneWidget);
    expect(find.text('24 views'), findsOneWidget);
    expect(find.byType(ProductStatusBadge), findsOneWidget);

    await tester.tap(find.text('Mark as Sold Out'));
    expect(soldTapped, isTrue);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    expect(deleteTapped, isTrue);
  });

  testWidgets('SoldOutConfirmationDialog displays exact prompt and confirms',
      (tester) async {
    bool? dialogResult;
    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              dialogResult = await SoldOutConfirmationDialog.show(
                ctx,
                productTitle: 'Timket Gold Kemis',
              );
            },
            child: const Text('Open Sold Dialog'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Sold Dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Have you successfully sold this product?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Yes, Mark as Sold'));
    await tester.pumpAndSettle();
    expect(dialogResult, isTrue);
  });

  testWidgets('DeleteConfirmationDialog displays exact prompt and confirms',
      (tester) async {
    bool? dialogResult;
    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              dialogResult = await DeleteConfirmationDialog.show(
                ctx,
                productTitle: 'Timket Gold Kemis',
              );
            },
            child: const Text('Open Delete Dialog'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Delete Dialog'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Are you sure you want to delete this product? This action may not be reversible.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete Product'));
    await tester.pumpAndSettle();
    expect(dialogResult, isTrue);
  });

  testWidgets('ProductCard displays Buy badge and full price for sale items',
      (tester) async {
    const saleProduct = ProductModel(
      id: 'sale-1',
      title: 'Traditional Woven Mesob & Jebena Set',
      description: 'Handwoven natural grass Mesob set.',
      price: 4800,
      listingType: ListingType.buy,
      category: 'Handmade Products',
      location: 'Addis Ababa',
      seller: ProductSeller(id: 's2', fullName: 'Kenenisa Crafts'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 310,
            child: ProductCard(
              product: saleProduct,
              onTap: () {},
              onWishlistTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Buy'), findsOneWidget);
    expect(find.text('4,800 ETB'), findsOneWidget);
  });

  test('ProductModel parses Rent/Sale fields and constraints cleanly', () {
    final rental = ProductModel.fromJson(const {
      'id': 'rent-1',
      'title': 'Raya Habesha Kemis',
      'description': 'Handwoven cotton rental gown',
      'price': 1500,
      'listingType': 'RENT',
      'rentPeriod': 'day',
      'securityDeposit': 2500,
      'minimumRentalDuration': '1 day',
      'maximumRentalDuration': '14 days',
      'rentalTerms': 'Valid ID required',
      'deliveryOptions': 'Pickup & Delivery',
      'availabilityStatus': 'available',
      'category': 'Habesha Kemis',
      'location': 'Addis Ababa, Bole',
    });

    expect(rental.listingType, ListingType.rent);
    expect(rental.rentPeriod, 'day');
    expect(rental.securityDeposit, 2500);
    expect(rental.minimumRentalDuration, '1 day');
    expect(rental.maximumRentalDuration, '14 days');
    expect(rental.rentalTerms, 'Valid ID required');
    expect(rental.deliveryOptions, 'Pickup & Delivery');
    expect(rental.availabilityStatus, 'available');
  });

  test('ConversationModel and ChatMessageModel parse backend chat payloads', () {
    final conv = ConversationModel.fromJson(const {
      'id': 'conv-101',
      'buyerId': 'buyer-1',
      'vendorId': 'vendor-1',
      'productId': 'prod-7',
      'unreadCount': 2,
      'muted': false,
      'archived': false,
      'blocked': false,
      'blockedByMe': false,
      'lastMessageAt': '2026-12-22T14:00:00Z',
      'otherParticipant': {
        'id': 'vendor-1',
        'fullName': 'Mimi Artisan',
        'isVerified': true,
        'isOnline': true,
      },
      'product': {
        'id': 'prod-7',
        'title': 'Royal Habesha Kemis',
        'price': 1800,
        'listingType': 'RENT',
        'rentPeriod': 'day',
        'status': 'active',
      },
      'lastMessage': {
        'senderId': 'vendor-1',
        'messageText': 'Yes, available for this Friday!',
      },
    });

    expect(conv.id, 'conv-101');
    expect(conv.unreadCount, 2);
    expect(conv.otherParticipant.fullName, 'Mimi Artisan');
    expect(conv.otherParticipant.isOnline, isTrue);
    expect(conv.product?.listingType, ListingType.rent);
    expect(conv.product?.rentPeriod, 'day');
    expect(conv.lastMessageText, 'Yes, available for this Friday!');
    expect(InboxFilter.unread.value, 'unread');

    final msg = ChatMessageModel.fromJson(const {
      'id': 'msg-55',
      'conversationId': 'conv-101',
      'senderId': 'buyer-1',
      'messageType': 'image',
      'messageText': 'Can I pick up at Bole?',
      'deliveryStatus': 'read',
      'replyToMessageId': 'msg-54',
      'replyTo': {
        'id': 'msg-54',
        'senderId': 'vendor-1',
        'messageText': 'Yes, available for this Friday!',
      },
      'attachments': [
        {
          'fileUrl': '/uploads/chat/sample.jpg',
          'fileType': 'image/jpeg',
          'fileSize': 20480,
        },
      ],
      'createdAt': '2026-12-22T14:02:00Z',
    });

    expect(msg.id, 'msg-55');
    expect(msg.deliveryStatus, 'read');
    expect(msg.replyTo?.senderId, 'vendor-1');
    expect(msg.attachments.length, 1);
    expect(msg.attachments.first.fileUrl, '/uploads/chat/sample.jpg');
  });

  test('PaymentMethodModel parses dynamic backend top-up configuration', () {
    final method = PaymentMethodModel.fromJson(const {
      'id': 'paycfg-chapa',
      'code': 'chapa',
      'name': 'Chapa Gateway',
      'description': 'Cards and Ethiopian bank wallets',
      'minAmount': 50,
      'maxAmount': 100000,
      'feePercent': 1.5,
      'flatFee': 5,
      'presetAmounts': [100, 500, 1000, 2500],
      'instructions': 'Complete checkout to credit your wallet.',
      'enabled': true,
    });

    expect(method.code, 'chapa');
    expect(method.minAmount, 50);
    expect(method.maxAmount, 100000);
    expect(method.feePercent, 1.5);
    expect(method.flatFee, 5);
    expect(method.presetAmounts, [100, 500, 1000, 2500]);
    expect(method.instructions, 'Complete checkout to credit your wallet.');
    expect(method.enabled, isTrue);
  });

  test('WalletSummary and WalletTopUpRequestModel parse OCR & verification fields', () {
    final summary = WalletSummary.fromJson(const {
      'balance': 1250,
      'totalTopUps': 2000,
      'totalPostingDeductions': 750,
      'pendingAmount': 500,
      'pendingTopUpCount': 1,
      'rejectedTopUpCount': 2,
      'currency': 'ETB',
    });

    expect(summary.balance, 1250);
    expect(summary.pendingTopUpCount, 1);
    expect(summary.rejectedTopUpCount, 2);

    final req = WalletTopUpRequestModel.fromJson(const {
      'id': 'topreq-101',
      'paymentProvider': 'telebirr',
      'providerName': 'Telebirr',
      'requestedAmount': 500,
      'feeAmount': 0,
      'totalPayable': 500,
      'currency': 'ETB',
      'transactionReference': 'TB98234100',
      'extractedAmount': 500,
      'senderName': 'Abebe Bikila',
      'senderPhone': '+251911223344',
      'ocrStatus': 'COMPLETED',
      'ocrConfidence': 91.5,
      'suspiciousSignals': ['SIMILAR_AMOUNT_AND_DATE'],
      'verificationStatus': 'PENDING_REVIEW',
      'lockedForUserEdit': true,
    });

    expect(req.id, 'topreq-101');
    expect(req.transactionReference, 'TB98234100');
    expect(req.ocrConfidence, 91.5);
    expect(req.isPendingAdminReview, isTrue);
    expect(req.humanStatusLabel, 'Pending Admin Review');
    expect(req.lockedForUserEdit, isTrue);
  });

  testWidgets('TibebModeBar triggers Rent, Buy, and Explore All callbacks',
      (tester) async {
    var rentTapped = false;
    var buyTapped = false;
    var exploreTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TibebModeBar(
              isRentSelected: true,
              onSelectRent: () => rentTapped = true,
              onSelectBuy: () => buyTapped = true,
              onExploreAll: () => exploreTapped = true,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Rent'));
    await tester.tap(find.text('Buy'));
    await tester.tap(find.text('Explore All'));
    expect(rentTapped, isTrue);
    expect(buyTapped, isTrue);
    expect(exploreTapped, isTrue);
  });

  test('NotificationItem and UserSettingsModel parse categories, deep links, and preferences', () {
    final item = NotificationItem.fromJson(const {
      'id': 'notif-1',
      'type': 'new_message',
      'category': 'messages',
      'priority': 'high',
      'title': 'Mimi Artisan · Habesha Kemis',
      'body': 'Yes, available this weekend!',
      'isRead': false,
      'targetType': 'conversation',
      'targetId': 'conv-101',
      'deepLink': '/messages/conv-101',
      'createdAt': '2026-12-22T15:00:00Z',
    });

    expect(item.type, NotificationType.newMessage);
    expect(item.category, 'messages');
    expect(item.deepLink, '/messages/conv-101');
    expect(item.isRead, isFalse);
    expect(NotificationCategoryTab.values.length, 8);

    final settings = UserSettingsModel.fromJson(const {
      'pushEnabled': true,
      'messageEnabled': false,
      'rentalEnabled': true,
      'promotionEnabled': false,
      'systemEnabled': true,
    });

    expect(settings.pushNotifications, isTrue);
    expect(settings.messageNotifications, isFalse);
    expect(settings.rentalNotifications, isTrue);
    expect(settings.toNotificationPrefsPayload()['messageEnabled'], isFalse);
  });

  test('AdvertisementModel parses designConfig and validates safe destinations', () {
    final ad = AdvertisementModel.fromJson(const {
      'id': 'ad_test_1',
      'title': 'Timket Cultural Promo',
      'slogan': 'Save on ceremonial sets',
      'description': 'Handwoven heritage attire.',
      'imageUrl': 'assets/images/products/timket_banner.jpg',
      'destinationUrl': '/discover?listingType=RENT',
      'buttonText': 'Rent Now',
      'displayStyle': 'split_card',
      'placement': 'RENT_SECTION',
      'designConfig': {
        'backgroundColor': '#0E4B30',
        'textColor': '#FFFFFF',
        'buttonColor': '#D99B26',
        'buttonTextColor': '#1B1B1B',
        'badgeText': 'RENTAL SPECIAL',
      },
    });

    expect(ad.id, 'ad_test_1');
    expect(ad.displayStyle, 'split_card');
    expect(ad.designConfig.badgeText, 'RENTAL SPECIAL');
    expect(AdvertisementModel.isSafeDestination(ad.destinationUrl), isTrue);
    expect(AdvertisementModel.isSafeDestination('https://shiromeda.com/campaign'), isTrue);
    expect(AdvertisementModel.isSafeDestination('javascript:alert(1)'), isFalse);
    expect(AdvertisementModel.isSafeDestination('data:text/html,<script>'), isFalse);
  });

  testWidgets('AdBannerWidget renders multiple templates and supports floating dismiss',
      (tester) async {
    var dismissed = false;
    final ad = AdvertisementModel(
      id: 'ad_float_1',
      title: 'Timket Flash Offer',
      slogan: 'Limited artisan weaving sets',
      description: 'Special campaign',
      imageUrl: 'assets/images/products/timket_banner.jpg',
      destinationUrl: '/discover',
      buttonText: 'Explore Now',
      displayStyle: 'floating_card',
      designConfig: const AdDesignConfig(
        backgroundColor: '#0E4B30',
        textColor: '#FFFFFF',
        buttonColor: '#D99B26',
        buttonTextColor: '#1B1B1B',
      ),
      placement: 'HOME_PROMO',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          advertisementRepositoryProvider.overrideWithValue(_NoopAdRepo()),
        ],
        child: MaterialApp(
          theme: ShiromedaTheme.light,
          home: Scaffold(
            body: AdBannerWidget(
              ad: ad,
              onDismiss: () => dismissed = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Timket Flash Offer'), findsOneWidget);
    expect(find.text('Explore Now'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(dismissed, isTrue);
  });

  testWidgets('ShiromedaLogo switches to Yellow & White mark and White text in dark theme',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.dark,
        home: const Scaffold(
          body: ShiromedaLogo(size: 40),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    final asset = image.image as AssetImage;
    expect(asset.assetName, 'assets/images/shiromeda_mark_gold.png');

    final text = tester.widget<Text>(find.text('Shiromeda'));
    expect(text.style?.color, ShiromedaColors.white);
  });

  test('Light and Dark palettes meet WCAG AA contrast for primary & secondary text', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      final bright = la > lb ? la : lb;
      final dark = la > lb ? lb : la;
      return (bright + 0.05) / (dark + 0.05);
    }

    for (final p in [ShiromedaPalette.light, ShiromedaPalette.dark]) {
      expect(contrast(p.primaryText, p.background), greaterThanOrEqualTo(4.5));
      expect(contrast(p.primaryText, p.cardBackground), greaterThanOrEqualTo(4.5));
      expect(contrast(p.secondaryText, p.background), greaterThanOrEqualTo(4.5));
      expect(contrast(p.secondaryText, p.cardBackground), greaterThanOrEqualTo(4.5));
      expect(contrast(p.primaryText, p.elevatedSurface), greaterThanOrEqualTo(4.5));
    }

    expect(ShiromedaPalette.light.background, const Color(0xFFFFFFFF));
    expect(ShiromedaPalette.dark.background, const Color(0xFF101713));
    expect(ShiromedaPalette.dark.cardBackground, const Color(0xFF202C24));
    expect(ShiromedaPalette.dark.elevatedSurface, const Color(0xFF1C2820));
  });

  testWidgets('Dark theme components avoid white surfaces and maintain dark hierarchy',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ShiromedaTheme.dark,
        home: Scaffold(
          body: Column(
            children: [
              const AppCard(
                child: Text('Dark Card Content'),
              ),
              AppPrimaryButton(
                label: 'Continue',
                onPressed: () {},
              ),
              const AppTextField(
                labelText: 'Search',
                hintText: 'Habesha Kemis',
              ),
            ],
          ),
          bottomNavigationBar: ShiromedaBottomNav(
            currentIndex: 0,
            onTabSelected: (_) {},
            onSellPressed: () {},
            strings: AppStrings(AppLanguage.english),
          ),
        ),
      ),
    );

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(
      Theme.of(tester.element(find.text('Dark Card Content'))).scaffoldBackgroundColor,
      const Color(0xFF101713),
    );
    expect(scaffold, isNotNull);

    final cardContainer = tester.widget<Container>(
      find.descendant(
        of: find.byType(AppCard),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = cardContainer.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF202C24));
    expect(decoration.color, isNot(Colors.white));
  });
}
