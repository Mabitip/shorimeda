/// Centralized Next.js REST API endpoints.
/// Never hardcode endpoint strings inside UI widgets or notifiers.
abstract final class ApiEndpoints {
  // Auth & Session
  static const String register = '/api/auth/register';
  static const String login = '/api/auth/login';
  static const String googleLogin = '/api/auth/google';
  static const String authMe = '/api/auth/me';
  static const String logout = '/api/auth/logout';
  static const String refreshToken = '/api/auth/refresh';
  static const String forgotPassword = '/api/auth/forgot-password';
  static const String resetPassword = '/api/auth/reset-password';
  static const String changePassword = '/api/auth/change-password';
  static const String verifyOtp = '/api/auth/verify-otp';
  static const String resendOtp = '/api/auth/resend-otp';

  // User Profile, Security, Settings & Creators
  static const String me = '/api/users/me';
  static const String updateProfile = '/api/users/me';
  static const String deleteAccount = '/api/users/me';
  static const String verifyContact = '/api/users/me/verify-contact';
  static const String userSettings = '/api/users/me/settings';
  static const String activeSessions = '/api/users/me/sessions';
  static String revokeSession(String id) => '/api/users/me/sessions/$id';
  static const String recentlyViewed = '/api/users/me/recently-viewed';
  static const String registerDeviceToken = '/api/users/me/device-token';
  static const String featuredCreators = '/api/creators/featured';
  static String creatorProducts(String sellerId) =>
      '/api/sellers/$sellerId/products';
  static String toggleFollowCreator(String creatorId) =>
      '/api/creators/$creatorId/follow';

  // Home & Discovery
  static const String homeFeed = '/api/home';
  static const String banners = '/api/banners';
  static const String categories = '/api/categories';
  static const String products = '/api/products';
  static String productDetail(String id) => '/api/products/$id';
  static String repostProduct(String id) => '/api/products/$id/repost';
  static String reportProduct(String id) => '/api/products/$id/report';
  static const String searchSuggestions = '/api/search/suggestions';

  // Seller & Daily Posting Policy
  static const String postingAllowance = '/api/listings/posting-allowance';
  static const String myProducts = '/api/users/me/products';
  static const String myProductsStats = '/api/users/me/products/stats';
  static const String uploadImages = '/api/uploads/images';
  static String productStatus(String id) => '/api/products/$id/status';
  static String markProductSold(String id) => '/api/products/$id/mark-sold';
  static String markProductAvailable(String id) =>
      '/api/products/$id/mark-available';
  static String productQuantity(String id) => '/api/products/$id/quantity';
  static String removeProductImage(String id) => '/api/products/$id/images';

  // Locations (Ethiopia administrative regions & reverse geocode)
  static const String locationRegions = '/api/locations/regions';
  static const String reverseGeocode = '/api/locations/reverse-geocode';

  // Orders
  static const String orders = '/api/orders';
  static String orderDetail(String id) => '/api/orders/$id';
  static String orderTracking(String id) => '/api/orders/$id/tracking';

  // Wishlist
  static const String wishlist = '/api/wishlist';
  static String wishlistItem(String productId) => '/api/wishlist/$productId';

  // Wallet & Ethiopian Payments (Telebirr, etc.)
  static const String wallet = '/api/wallet';
  static const String walletTransactions = '/api/wallet/transactions';
  static String walletTransactionDetail(String id) =>
      '/api/wallet/transactions/$id';
  static const String paymentMethods = '/api/payments/methods';
  static const String initiateTopUp = '/api/wallet/topup/initiate';
  static String verifyTopUp(String reference) =>
      '/api/wallet/topup/verify/$reference';
  static const String topUpRequests = '/api/wallet/topup-requests';
  static String topUpRequestDetail(String id) =>
      '/api/wallet/topup-requests/$id';
  static String topUpRequestSubmit(String id) =>
      '/api/wallet/topup-requests/$id/submit';
  static String topUpRequestReceipt(String id) =>
      '/api/wallet/topup-requests/$id/receipt';

  // Notifications & Device Tokens
  static const String notifications = '/api/notifications';
  static const String notificationEvents = '/api/notifications/events';
  static const String notificationsUnreadCount = '/api/notifications/unread-count';
  static String markNotificationRead(String id) =>
      '/api/notifications/$id/read';
  static const String markAllNotificationsRead = '/api/notifications/read-all';
  static String deleteNotification(String id) => '/api/notifications/$id';
  static const String notificationPreferences = '/api/notification-preferences';
  static const String registerDevice = '/api/devices/register';
  static String unregisterDevice(String id) => '/api/devices/$id';

  // Customer Support
  static const String supportConfig = '/api/support/config';
  static const String supportTickets = '/api/support/tickets';

  // Buyer/Renter-to-Vendor Messaging
  static const String conversations = '/api/conversations';
  static String conversationDetail(String id) => '/api/conversations/$id';
  static String conversationEvents(String id) => '/api/conversations/$id/events';
  static String conversationMessages(String id) =>
      '/api/conversations/$id/messages';
  static String conversationMessageDetail(String convId, String msgId) =>
      '/api/conversations/$convId/messages/$msgId';
  static String deleteConversationMessage(String convId, String msgId) =>
      '/api/conversations/$convId/messages/$msgId';
  static String conversationMessageReactions(String convId, String msgId) =>
      '/api/conversations/$convId/messages/$msgId/reactions';
  static String conversationMessageForward(String convId, String msgId) =>
      '/api/conversations/$convId/messages/$msgId/forward';
  static String markConversationRead(String id) => '/api/conversations/$id/read';
  static String reportConversation(String id) => '/api/conversations/$id/report';
  static const String unreadMessageCount = '/api/messages/unread-count';
  static const String uploadChatImages = '/api/messages/upload';
  static const String uploadChatAttachments = '/api/chat/attachments';
  static const String chatSavedReplies = '/api/chat/saved-replies';
  static String deleteChatSavedReply(String id) => '/api/chat/saved-replies/$id';
  static const String chatPrivacy = '/api/chat/privacy';
  static const String chatBlockedUsers = '/api/chat/blocked-users';
  static String chatBlockUser(String userId) => '/api/chat/users/$userId/block';

  // Advertisements
  static const String advertisements = '/api/advertisements';
  static const String activeAdvertisements = '/api/advertisements/active';
  static String advertisementImpression(String id) =>
      '/api/advertisements/$id/impression';
  static String advertisementClick(String id) => '/api/advertisements/$id/click';
}
