import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/otp_verification_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/discover/discover_screen.dart';
import '../features/discover/search_screen.dart';
import '../features/home/home_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/messages/screens/blocked_users_screen.dart';
import '../features/messages/screens/chat_settings_screen.dart';
import '../features/messages/screens/chat_thread_screen.dart';
import '../features/messages/screens/inbox_screen.dart';
import '../features/messages/screens/saved_replies_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/orders/my_orders_screen.dart';
import '../features/orders/order_detail_screen.dart';
import '../features/products/models/product_location_model.dart';
import '../features/products/screens/create_product_screen.dart';
import '../features/products/screens/edit_product_screen.dart';
import '../features/products/screens/my_products_screen.dart';
import '../features/products/screens/product_details_screen.dart';
import '../features/products/screens/product_location_screen.dart';
import '../features/products/screens/sold_products_screen.dart';
import '../features/profile/account_screen.dart';
import '../features/profile/change_password_screen.dart';
import '../features/profile/delete_account_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/profile/info_pages_screen.dart';
import '../features/profile/recently_viewed_screen.dart';
import '../features/profile/vendor_storefront_screen.dart';
import '../features/settings/screens/about_screen.dart';
import '../features/settings/screens/account_security_screen.dart';
import '../features/settings/screens/appearance_settings_screen.dart';
import '../features/settings/screens/language_settings_screen.dart';
import '../features/settings/screens/notification_settings_screen.dart';
import '../features/settings/screens/privacy_settings_screen.dart';
import '../features/settings/screens/settings_router_screen.dart';
import '../features/shell/main_shell.dart';
import '../features/splash/splash_screen.dart';
import '../features/support/support_screen.dart';
import '../features/wallet/top_up_screen.dart';
import '../features/wallet/transaction_detail_screen.dart';
import '../features/wallet/transaction_history_screen.dart';
import '../features/wallet/wallet_screen.dart';
import '../features/wishlist/saved_screen.dart';
import '../models/order_model.dart';
import '../models/product_model.dart';
import '../models/wallet_model.dart';
import '../providers/auth_provider.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  final protectedPaths = {
    '/sell',
    '/wallet',
    '/wallet/top-up',
    '/wallet/transactions',
    '/profile/edit',
    '/profile/change-password',
    '/profile/delete-account',
    '/my-products',
    '/my-products/sold',
    '/products/location',
    '/orders',
    '/settings/privacy',
    '/settings/security',
    '/messages',
  };

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final location = state.matchedLocation;
      final isProtected = protectedPaths.contains(location) ||
          location.startsWith('/orders/') ||
          location.startsWith('/my-products/') ||
          location.startsWith('/wallet/transactions/') ||
          location.startsWith('/messages/');
      if (isProtected && !auth.isAuthenticated) {
        return '/login';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/otp',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return OtpVerificationScreen(
            identifier: extra?['identifier']?.toString(),
            otpReference: extra?['otpReference']?.toString(),
            purpose: extra?['purpose']?.toString(),
          );
        },
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return ResetPasswordScreen(
            identifier: extra?['identifier']?.toString(),
            otpReference: extra?['otpReference']?.toString(),
            code: extra?['code']?.toString(),
            resetToken: extra?['resetToken']?.toString(),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                builder: (_, _) => const DiscoverScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/saved',
                builder: (_, _) => const SavedScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/account',
                builder: (_, _) => const AccountScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SearchScreen(),
      ),
      GoRoute(
        path: '/product/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ProductDetailsScreen(
          productId: state.pathParameters['id'] ?? '',
          initialProduct:
              state.extra is ProductModel ? state.extra as ProductModel : null,
        ),
      ),
      GoRoute(
        path: '/seller/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => VendorStorefrontScreen(
          sellerId: state.pathParameters['id'] ?? '',
          initialSeller: state.extra is ProductSeller
              ? state.extra as ProductSeller
              : null,
        ),
      ),
      GoRoute(
        path: '/sell',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const CreateProductScreen(),
      ),
      GoRoute(
        path: '/products/location',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ProductLocationScreen(
          initialLocation: state.extra is ProductLocationModel
              ? state.extra as ProductLocationModel
              : null,
        ),
      ),
      GoRoute(
        path: '/wallet',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const WalletScreen(),
      ),
      GoRoute(
        path: '/wallet/top-up',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const TopUpScreen(),
      ),
      GoRoute(
        path: '/wallet/transactions',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const TransactionHistoryScreen(),
      ),
      GoRoute(
        path: '/wallet/transactions/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => TransactionDetailScreen(
          transactionId: state.pathParameters['id'] ?? '',
          initialTransaction: state.extra is WalletTransaction
              ? state.extra as WalletTransaction
              : null,
        ),
      ),
      GoRoute(
        path: '/profile/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/profile/change-password',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/profile/delete-account',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const DeleteAccountScreen(),
      ),
      GoRoute(
        path: '/my-products',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) {
          final statusParam = state.uri.queryParameters['status'];
          final initialStatus = statusParam != null && statusParam.isNotEmpty
              ? ProductStatus.fromString(statusParam)
              : null;
          return MyProductsScreen(initialStatus: initialStatus);
        },
      ),
      GoRoute(
        path: '/my-products/sold',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SoldProductsScreen(),
      ),
      GoRoute(
        path: '/my-products/:id/edit',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => EditProductScreen(
          productId: state.pathParameters['id'] ?? '',
          initialProduct:
              state.extra is ProductModel ? state.extra as ProductModel : null,
        ),
      ),
      GoRoute(
        path: '/recently-viewed',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const RecentlyViewedScreen(),
      ),
      GoRoute(
        path: '/orders',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => MyOrdersScreen(
          initialTab: state.uri.queryParameters['tab'],
        ),
      ),
      GoRoute(
        path: '/orders/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => OrderDetailScreen(
          orderId: state.pathParameters['id'] ?? '',
          initialOrder:
              state.extra is OrderModel ? state.extra as OrderModel : null,
        ),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/messages',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const InboxScreen(),
      ),
      GoRoute(
        path: '/messages/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const ChatSettingsScreen(),
      ),
      GoRoute(
        path: '/messages/blocked',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const BlockedUsersScreen(),
      ),
      GoRoute(
        path: '/messages/saved-replies',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SavedRepliesScreen(),
      ),
      GoRoute(
        path: '/messages/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => ChatThreadScreen(
          conversationId: state.pathParameters['id']!,
          initialDraftMessage:
              state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => SettingsRouterScreen(
          initialSection: state.uri.queryParameters['section'],
        ),
      ),
      GoRoute(
        path: '/settings/language',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const LanguageSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/appearance',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const AppearanceSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/settings/privacy',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const PrivacySettingsScreen(),
      ),
      GoRoute(
        path: '/settings/security',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const AccountSecurityScreen(),
      ),
      GoRoute(
        path: '/settings/about',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const AboutScreen(),
      ),
      GoRoute(
        path: '/support',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, _) => const SupportScreen(),
      ),
      GoRoute(
        path: '/info/:page',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (_, state) => InfoPageScreen(
          pageKey: state.pathParameters['page'] ?? 'help',
        ),
      ),
    ],
  );
});
