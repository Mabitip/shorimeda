import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiromeda/core/localization/app_localizations.dart';
import 'package:shiromeda/core/theme/shiromeda_colors.dart';
import 'package:shiromeda/core/theme/shiromeda_theme.dart';
import 'package:shiromeda/core/utils/formatters.dart';
import 'package:shiromeda/core/utils/validators.dart';
import 'package:shiromeda/models/banner_model.dart';
import 'package:shiromeda/models/order_model.dart';
import 'package:shiromeda/models/paginated_response.dart';
import 'package:shiromeda/models/posting_allowance_model.dart';
import 'package:shiromeda/models/product_model.dart';
import 'package:shiromeda/models/user_settings_model.dart';
import 'package:shiromeda/models/wallet_model.dart';

void main() {
  group('PostingAllowance daily free policy', () {
    test('allows free posting when remainingFreeToday > 0', () {
      final allowance = PostingAllowance.fromJson(const {
        'dailyFreeLimit': 2,
        'usedFreeToday': 0,
        'remainingFreeToday': 2,
        'paidPostFeeEtb': 50,
        'walletBalanceEtb': 0,
      });

      expect(allowance.canPostForFree, isTrue);
      expect(allowance.requiresWalletPayment, isFalse);
      expect(allowance.remainingFreeToday, 2);
      expect(allowance.dailyFreeLimit, 2);
    });

    test('requires wallet balance when 0/2 free posts remain', () {
      final insufficient = PostingAllowance.fromJson(const {
        'dailyFreeLimit': 2,
        'usedFreeToday': 2,
        'remainingFreeToday': 0,
        'paidPostFeeEtb': 50,
        'walletBalanceEtb': 25,
      });
      expect(insufficient.canPostForFree, isFalse);
      expect(insufficient.requiresWalletPayment, isTrue);
      expect(insufficient.hasSufficientBalance, isFalse);

      final sufficient = PostingAllowance.fromJson(const {
        'dailyFreeLimit': 2,
        'usedFreeToday': 2,
        'remainingFreeToday': 0,
        'paidPostFeeEtb': 50,
        'walletBalanceEtb': 150,
      });
      expect(sufficient.requiresWalletPayment, isTrue);
      expect(sufficient.hasSufficientBalance, isTrue);
    });
  });

  group('Models & Formatters', () {
    test('parses ProductModel for Rent and Buy listings', () {
      final product = ProductModel.fromJson(const {
        'id': 'p-1',
        'title': 'Gondar Style Habesha Kemis',
        'description': 'Handwoven cotton dress with gold tibeb.',
        'price': 1800,
        'listingType': 'rent',
        'rentPeriod': 'day',
        'category': 'Habesha Kemis',
        'location': 'Addis Ababa',
        'rating': 4.9,
        'viewsCount': 42,
      });

      expect(product.listingType, ListingType.rent);
      expect(product.viewsCount, 42);
      expect(
        Formatters.etb(product.price, isRent: true, rentPeriod: product.rentPeriod),
        '1,800 ETB / day',
      );
      expect(Formatters.etb(6500), '6,500 ETB');
    });

    test('parses PaginatedResponse, WalletTransaction, and PaymentVerificationResult', () {
      final page = PaginatedResponse<ProductModel>.fromJson(
        const {
          'items': [
            {
              'id': '1',
              'title': 'Mesob & Jebena Set',
              'description': 'Handmade',
              'price': 4800,
              'category': 'Handmade Products',
              'location': 'Addis Ababa',
            }
          ],
          'page': 1,
          'limit': 14,
          'total': 30,
          'hasMore': true,
        },
        ProductModel.fromJson,
      );
      expect(page.items.length, 1);
      expect(page.hasMore, isTrue);

      final verified = PaymentVerificationResult.fromJson(const {
        'reference': 'TX-123',
        'status': 'completed',
        'verified': true,
        'newBalance': 12450,
      });
      expect(verified.verified, isTrue);
      expect(verified.newBalance, 12450);

      final refundedTx = WalletTransaction.fromJson(const {
        'id': 'tx-9',
        'type': 'refund',
        'amount': 500,
        'status': 'refunded',
        'description': 'Order refund',
      });
      expect(refundedTx.type, WalletTransactionType.refund);
      expect(refundedTx.status, WalletTransactionStatus.refunded);
      expect(refundedTx.isCredit, isTrue);
    });

    test('parses OrderModel and UserSettingsModel', () {
      final order = OrderModel.fromJson(const {
        'id': 'ord-1',
        'orderNumber': 'SH-2026-01',
        'productTitle': 'Raya Kemis',
        'totalAmount': 4200,
        'status': 'shipped',
        'trackingSteps': [
          {'title': 'Order Placed', 'isCompleted': true},
          {'title': 'Shipped', 'isCompleted': true},
        ],
      });
      expect(order.status, OrderStatus.shipped);
      expect(order.trackingSteps.length, 2);

      final settings = UserSettingsModel.fromJson(const {
        'pushNotifications': true,
        'promotionalNotifications': true,
        'preferredLanguage': 'ti',
      });
      expect(settings.promotionalNotifications, isTrue);
      expect(settings.preferredLanguage, 'ti');
    });

    test('parses CreatorSpotlight dynamically with productCount and converts to ProductSeller', () {
      final creator = CreatorSpotlight.fromJson(const {
        'id': 'user-42',
        'fullName': 'Addis Tibeb Studio',
        'username': 'addis_tibeb',
        'avatarUrl': 'https://example.com/avatar.jpg',
        'location': 'Addis Ababa',
        'isVerified': true,
        'isFollowing': true,
        'rating': 4.95,
        'productCount': 12,
        'followersCount': 84,
      });

      expect(creator.id, 'user-42');
      expect(creator.fullName, 'Addis Tibeb Studio');
      expect(creator.productCount, 12);
      expect(creator.followersCount, 84);
      expect(creator.isFollowing, isTrue);
      expect(creator.toJson()['productCount'], 12);

      final seller = creator.toProductSeller();
      expect(seller.id, 'user-42');
      expect(seller.fullName, 'Addis Tibeb Studio');
      expect(seller.avatarUrl, 'https://example.com/avatar.jpg');
      expect(seller.isVerified, isTrue);
    });
  });

  group('Validators & Localization', () {
    test('validates Ethiopian phone numbers and email/phone', () {
      expect(Validators.ethiopianPhone('+251911234567'), isNull);
      expect(Validators.ethiopianPhone('0911234567'), isNull);
      expect(Validators.ethiopianPhone('0711234567'), isNull);
      expect(Validators.ethiopianPhone('12345'), isNotNull);
      expect(Validators.emailOrEthiopianPhone('hanna@shiromeda.et'), isNull);
      expect(Validators.emailOrEthiopianPhone('+251911234567'), isNull);
    });

    test('validates strong passwords, confirmation, OTP, and positive ETB amount', () {
      expect(Validators.strongPassword('weak'), isNotNull);
      expect(Validators.strongPassword('lowercase12'), isNotNull);
      expect(Validators.strongPassword('StrongPass1'), isNull);
      expect(Validators.confirmPassword('StrongPass1', 'StrongPass1'), isNull);
      expect(Validators.confirmPassword('Mismatch1', 'StrongPass1'), isNotNull);
      expect(Validators.otpCode('123456'), isNull);
      expect(Validators.otpCode('123'), isNotNull);
      expect(Validators.positiveAmount('250', min: 10, max: 1000), isNull);
      expect(Validators.positiveAmount('5', min: 10, max: 1000), isNotNull);
      expect(Validators.positiveAmount('1500', min: 10, max: 1000), isNotNull);
    });

    test('supports English, Amharic, Afaan Oromo, and Tigrinya translations', () {
      expect(AppLanguage.values.length, 4);
      expect(const AppStrings(AppLanguage.english).navAccount, 'Profile');
      expect(const AppStrings(AppLanguage.amharic).navAccount, 'መገለጫ');
      expect(const AppStrings(AppLanguage.afaanOromoo).navAccount, 'Eenyummaa');
      expect(const AppStrings(AppLanguage.tigrinya).navAccount, 'መገለጺ');
    });

    test('Light theme is pure white with Deep Green primary and Gold accent', () {
      final theme = ShiromedaTheme.light;
      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, ShiromedaColors.white);
      expect(theme.colorScheme.primary, ShiromedaColors.deepGreen);
      expect(theme.colorScheme.secondary, ShiromedaColors.ethiopianGold);
      expect(theme.appBarTheme.backgroundColor, ShiromedaColors.white);
      expect(theme.cardTheme.color, ShiromedaColors.white);
    });
  });
}
