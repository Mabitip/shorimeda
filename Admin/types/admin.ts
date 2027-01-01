export type AdminRole =
  | 'super_admin'
  | 'administrator'
  | 'product_manager'
  | 'customer_support'
  | 'finance_manager'
  | 'content_manager';

export type AdminPermission =
  | 'dashboard:view'
  | 'users:read'
  | 'users:write'
  | 'users:delete'
  | 'products:read'
  | 'products:write'
  | 'products:approve'
  | 'products:delete'
  | 'categories:read'
  | 'categories:write'
  | 'orders:read'
  | 'orders:write'
  | 'orders:refund'
  | 'wallets:read'
  | 'wallets:adjust'
  | 'payments:read'
  | 'payments:investigate'
  | 'posting_fees:read'
  | 'posting_fees:write'
  | 'locations:read'
  | 'locations:write'
  | 'reports:read'
  | 'reports:moderate'
  | 'notifications:read'
  | 'notifications:send'
  | 'content:read'
  | 'content:write'
  | 'admins:read'
  | 'admins:write'
  | 'audit_logs:read'
  | 'settings:read'
  | 'settings:write';

export interface AdminUser {
  id: string;
  fullName: string;
  email: string;
  phone?: string;
  avatarUrl?: string;
  role: AdminRole;
  permissions: AdminPermission[];
  status: 'active' | 'suspended';
  lastLoginAt?: string;
  createdAt?: string;
}

export interface PaginatedResponse<T> {
  items: T[];
  page: number;
  limit: number;
  total: number;
  totalPages: number;
  hasMore: boolean;
}

export interface DashboardKpis {
  totalUsers: number;
  activeUsers: number;
  totalProducts: number;
  activeProducts: number;
  pendingProducts: number;
  soldProducts: number;
  totalRentalListings: number;
  totalSaleListings: number;
  pendingRentalApprovals: number;
  pendingSaleApprovals: number;
  totalOrders: number;
  pendingOrders: number;
  totalWalletLiabilityEtb: number;
  totalWalletTopUpsEtb: number;
  totalPostingRevenueEtb: number;
}

export interface TimeSeriesPoint {
  label: string;
  value: number;
  secondaryValue?: number;
}

export interface CategoryDistributionPoint {
  name: string;
  count: number;
}

export interface RecentActivityItem {
  id: string;
  type:
    | 'user_registered'
    | 'product_submitted'
    | 'product_approved'
    | 'product_rejected'
    | 'wallet_topup'
    | 'order_created'
    | 'report_submitted';
  title: string;
  description: string;
  actor?: string;
  timestamp: string;
}

export interface DashboardOverview {
  kpis: DashboardKpis;
  charts: {
    userGrowth: TimeSeriesPoint[];
    productTrends: TimeSeriesPoint[];
    ordersTrend: TimeSeriesPoint[];
    categoryDistribution: CategoryDistributionPoint[];
    walletTopUps: TimeSeriesPoint[];
    postingRevenue: TimeSeriesPoint[];
  };
  recentActivities: RecentActivityItem[];
}

export type UserAccountStatus = 'active' | 'suspended' | 'pending' | 'deactivated';

export interface MarketplaceUser {
  id: string;
  fullName: string;
  email: string;
  phone: string;
  avatarUrl?: string;
  location?: string;
  status: UserAccountStatus;
  isVerified: boolean;
  totalProducts: number;
  totalOrders: number;
  walletBalanceEtb: number;
  createdAt: string;
  adminNotes?: string;
  activities?: { id: string; action: string; timestamp: string }[];
}

export type ProductStatus =
  | 'draft'
  | 'pending'
  | 'active'
  | 'rejected'
  | 'sold'
  | 'expired'
  | 'suspended';

export interface MarketplaceProduct {
  id: string;
  title: string;
  description: string;
  priceEtb: number;
  listingType: 'buy' | 'rent';
  rentPeriod?: string;
  securityDeposit?: number;
  minimumRentalDuration?: string;
  maximumRentalDuration?: string;
  rentalTerms?: string;
  deliveryOptions?: string;
  availabilityStatus?: string;
  categoryId: string;
  categoryName: string;
  sellerId: string;
  sellerName: string;
  sellerEmail?: string;
  sellerPhone?: string;
  location: string;
  region?: string;
  city?: string;
  subCity?: string;
  condition: string;
  quantity: number;
  sizes: string[];
  colors: string[];
  material?: string;
  brand?: string;
  images: string[];
  thumbnailUrl?: string | null;
  status: ProductStatus;
  rejectionReason?: string;
  viewsCount: number;
  createdAt: string;
}

export interface CategoryItem {
  id: string;
  slug: string;
  name: string;
  nameAm?: string;
  nameOm?: string;
  nameTi?: string;
  icon?: string;
  imageUrl?: string;
  parentId?: string | null;
  sortOrder: number;
  isActive: boolean;
  productCount: number;
}

export type OrderStatus =
  | 'pending'
  | 'confirmed'
  | 'processing'
  | 'shipped'
  | 'delivered'
  | 'cancelled'
  | 'refunded';

export interface OrderItemRecord {
  id: string;
  orderNumber: string;
  customerId: string;
  customerName: string;
  customerEmail?: string;
  sellerId: string;
  sellerName: string;
  productTitle: string;
  quantity: number;
  totalPriceEtb: number;
  paymentStatus: 'paid' | 'pending' | 'failed' | 'refunded';
  orderStatus: OrderStatus;
  paymentMethod?: string;
  shippingAddress?: string;
  internalNotes?: string;
  createdAt: string;
  history?: { status: string; note?: string; actor?: string; timestamp: string }[];
}

export interface WalletOverview {
  totalLiabilitiesEtb: number;
  totalTopUpsEtb: number;
  totalDeductionsEtb: number;
  pendingTransactionsCount: number;
  failedTransactionsCount: number;
}

export interface UserWalletSummary {
  userId: string;
  userName: string;
  email: string;
  phone: string;
  balanceEtb: number;
  totalTopUpsEtb: number;
  totalDeductionsEtb: number;
  updatedAt?: string;
}

export interface WalletTransactionItem {
  id: string;
  userId: string;
  userName: string;
  type: 'topup' | 'post_deduction' | 'refund' | 'manual_credit' | 'manual_debit' | 'other';
  amountEtb: number;
  status: 'successful' | 'pending' | 'failed' | 'refunded';
  paymentMethod?: string;
  providerReference?: string;
  description: string;
  createdAt: string;
}

export interface PaymentTransactionItem {
  id: string;
  userId: string;
  userName: string;
  amountEtb: number;
  paymentMethod: string;
  providerReference: string;
  status: 'successful' | 'pending' | 'failed' | 'refunded';
  createdAt: string;
  safeProviderPayload?: Record<string, unknown>;
}

export interface WalletTopUpMethodConfig {
  id: string;
  code: string;
  name: string;
  providerType: 'mobile_money' | 'gateway' | 'bank_transfer';
  description?: string | null;
  environment: 'sandbox' | 'production';
  enabled: boolean;
  minAmountEtb: number;
  maxAmountEtb: number;
  feePercent: number;
  flatFeeEtb: number;
  presetAmounts: number[];
  merchantId?: string | null;
  shortCode?: string | null;
  accountName?: string | null;
  accountNumber?: string | null;
  checkoutBaseUrl?: string | null;
  callbackUrl?: string | null;
  hasSecret: boolean;
  secretKeyHint?: string | null;
  instructions?: string | null;
  sortOrder: number;
  createdAt: string;
  updatedAt: string;
}

export interface WalletTopUpLimits {
  currency: string;
  minTopUpEtb: number;
  maxTopUpEtb: number;
  telebirrEnabled: boolean;
}

export type TopUpVerificationStatus =
  | 'DRAFT'
  | 'UPLOADED'
  | 'OCR_PROCESSING'
  | 'OCR_FAILED'
  | 'PENDING_REVIEW'
  | 'UNDER_REVIEW'
  | 'APPROVED'
  | 'REJECTED'
  | 'DUPLICATE_DETECTED'
  | 'SUSPICIOUS'
  | 'CANCELLED'
  | 'EXPIRED';

export interface TopUpVerificationItem {
  id: string;
  userId: string;
  userName: string;
  userEmail: string;
  userPhone?: string | null;
  paymentProvider: string;
  providerName: string;
  requestedAmount: number;
  feeAmount: number;
  totalPayable: number;
  currency: string;
  transactionReference?: string | null;
  extractedAmount?: number | null;
  senderName?: string | null;
  senderPhone?: string | null;
  transactionDate?: string | null;
  ocrStatus: string;
  ocrConfidence: number;
  duplicateSignals: string[];
  suspiciousSignals: string[];
  verificationStatus: TopUpVerificationStatus;
  rejectionReason?: string | null;
  hasReceipt: boolean;
  createdAt: string;
}

export interface TopUpVerificationAuditEntry {
  id: string;
  actorType: string;
  actorId?: string | null;
  action: string;
  previousStatus?: string | null;
  newStatus?: string | null;
  verificationMethod?: string | null;
  notes?: string | null;
  createdAt: string;
}

export interface TopUpVerificationDetail extends TopUpVerificationItem {
  userCreatedAt?: string;
  userWalletBalanceEtb: number;
  normalizedTransactionReference?: string | null;
  paymentId?: string | null;
  receiptNumber?: string | null;
  receiverName?: string | null;
  receiverIdentifier?: string | null;
  transactionTime?: string | null;
  receiptMimeType?: string | null;
  receiptSizeBytes?: number | null;
  receiptFileHash?: string | null;
  receiptPreviewUrl?: string | null;
  ocrEngine?: string | null;
  ocrResult?: Record<string, unknown> | null;
  ocrRawText?: string | null;
  verificationMethod?: string | null;
  adminNote?: string | null;
  walletTransactionId?: string | null;
  approvedAt?: string | null;
  updatedAt: string;
  auditLogs: TopUpVerificationAuditEntry[];
  recentUserTransactions: {
    id: string;
    type: string;
    amountEtb: number;
    status: string;
    providerReference?: string | null;
    createdAt: string;
  }[];
}

export interface PostingFeeConfig {
  dailyFreeLimit: number;
  additionalPostFeeEtb: number;
  currency: string;
  effectiveDate?: string;
  applicableListingTypes: ('buy' | 'rent')[];
  stats?: {
    dailyFreePostsUsedToday: number;
    remainingFreePostsAggregate: number;
    paidPostingCount: number;
    totalPostingRevenueEtb: number;
  };
}

export interface LocationItem {
  id: string;
  name: string;
  level: 'region' | 'city' | 'town' | 'sub_city' | 'neighborhood';
  parentId?: string | null;
  parentName?: string;
  isActive: boolean;
  productCount: number;
}

export interface ModerationReport {
  id: string;
  targetType: 'product' | 'seller' | 'user';
  targetId: string;
  targetTitle: string;
  reporterName: string;
  reason: string;
  details?: string;
  status: 'open' | 'investigating' | 'resolved' | 'dismissed';
  assignedAdminId?: string;
  assignedAdminName?: string;
  internalNotes?: string;
  createdAt: string;
}

export interface AdminNotificationOverview {
  totalNotificationsSent: number;
  successfulDeliveries: number;
  failedDeliveries: number;
  totalUnreadNotifications: number;
  totalOpenedNotifications?: number;
  pendingCampaignsCount?: number;
  activeDevices: number;
  pushDeliveryRatePercent: number;
  promotionalCampaignsCount: number;
  scheduledCampaignsCount: number;
}

export interface AdminNotificationCampaign {
  id: string;
  title: string;
  message: string;
  type: 'announcement' | 'product' | 'wallet' | 'promotional' | 'individual' | 'order' | 'system';
  audience:
    | 'all_users'
    | 'buyers'
    | 'renters'
    | 'vendors'
    | 'rental_vendors'
    | 'sale_vendors'
    | 'selected_users'
    | 'single_user';
  targetUserIds?: string[];
  audienceConfig?: { location?: string; accountStatus?: string };
  deepLink?: string | null;
  imageUrl?: string | null;
  priority?: 'low' | 'normal' | 'high' | 'urgent';
  channels?: ('in_app' | 'push')[];
  scheduledAt?: string | null;
  expiresAt?: string | null;
  recurrenceRule?: 'none' | 'daily' | 'weekly' | 'monthly';
  deliveryStatus: 'sent' | 'scheduled' | 'queued' | 'processing' | 'failed' | 'cancelled' | 'expired';
  sentCount?: number;
  failedCount?: number;
  openedCount?: number;
  dispatchedAt?: string | null;
  createdAt: string;
}

export interface CmsBanner {
  id: string;
  title: string;
  subtitle?: string;
  imageUrl: string;
  occasion?: string;
  isActive: boolean;
  sortOrder: number;
}

export interface CmsFaq {
  id: string;
  category: string;
  question: string;
  answer: string;
  sortOrder: number;
}

export interface ContentManagementData {
  banners: CmsBanner[];
  featuredProductIds: string[];
  featuredCategoryIds: string[];
  aboutText: string;
  privacyPolicyText: string;
  termsText: string;
  helpContentText: string;
  faqs: CmsFaq[];
}

export interface AuditLogItem {
  id: string;
  adminId: string;
  adminName: string;
  adminRole: AdminRole;
  action: string;
  targetType: string;
  targetId: string;
  previousValue?: unknown;
  newValue?: unknown;
  reason?: string;
  ipAddress?: string;
  timestamp: string;
}

export interface SystemSettingsData {
  brand: {
    appName: string;
    logoUrl: string;
    supportEmail: string;
    supportPhone: string;
  };
  marketplace: {
    requireProductApproval: boolean;
    dailyFreePostLimit: number;
    paidPostFeeEtb: number;
    productExpirationDays: number;
  };
  financial: {
    currency: string;
    minTopUpEtb: number;
    maxTopUpEtb: number;
    telebirrEnabled: boolean;
  };
  application: {
    defaultLanguage: 'en' | 'am' | 'om' | 'ti';
    supportedLanguages: string[];
    maintenanceMode: boolean;
  };
  security: {
    sessionTimeoutMinutes: number;
    requireOtpForAdmins: boolean;
    maxLoginAttempts: number;
  };
}

export type AdDisplayStyle =
  | 'hero_banner'
  | 'minimal_banner'
  | 'split_card'
  | 'compact_card'
  | 'full_campaign_banner'
  | 'category_promo'
  | 'product_promo'
  | 'floating_card';

export type AdPlacement =
  | 'HOME_TOP'
  | 'HOME_PROMO'
  | 'BETWEEN_LISTINGS'
  | 'RENT_SECTION'
  | 'BUY_SECTION'
  | 'EXPLORE_SECTION'
  | 'CATEGORY_PAGE'
  | 'DISCOVERY_SECTION'
  | 'SEARCH_RESULTS';

export type AdStatus =
  | 'draft'
  | 'pending_approval'
  | 'scheduled'
  | 'active'
  | 'paused'
  | 'expired'
  | 'archived';

export interface AdDesignConfig {
  presetTheme?: string;
  textAlign?: 'left' | 'center' | 'right';
  imagePosition?: 'left' | 'right' | 'top' | 'background';
  textPosition?: 'left' | 'right' | 'bottom' | 'center';
  backgroundColor?: string;
  textColor?: string;
  buttonColor?: string;
  buttonTextColor?: string;
  borderRadius?: number;
  overlayIntensity?: number;
  bannerHeight?: number;
  focalPointX?: number;
  focalPointY?: number;
  badgeText?: string;
  priceText?: string;
}

export interface AdTargetAudience {
  audience:
    | 'all'
    | 'registered'
    | 'guest'
    | 'buyers'
    | 'vendors'
    | 'rental_interested'
    | 'sale_interested'
    | 'locations'
    | 'categories';
  locations?: string[];
  categories?: string[];
}

export interface AdvertisementItem {
  id: string;
  title: string;
  slogan: string;
  description: string;
  imageUrl: string;
  mobileImageUrl?: string | null;
  destinationUrl: string;
  buttonText: string;
  displayStyle: AdDisplayStyle;
  designConfig: AdDesignConfig;
  placement: AdPlacement;
  targetAudience: AdTargetAudience;
  status: AdStatus;
  priority: number;
  displayOrder: number;
  startAt?: string | null;
  endAt?: string | null;
  timezone: string;
  impressions?: number;
  uniqueImpressions?: number;
  clicks?: number;
  ctr?: number;
  createdAt: string;
  updatedAt: string;
}

export interface AdSettingsData {
  maxAdsPerPlacement: number;
  rotationIntervalSeconds: number;
  autoActivateScheduled: boolean;
  autoExpireEnded: boolean;
  enableFloatingPromo: boolean;
  analyticsRetentionDays: number;
  requireApproval: boolean;
  updatedAt: string;
}

export interface AdAnalyticsData {
  summary: {
    totalAds: number;
    activeAds: number;
    scheduledAds: number;
    draftAds: number;
    pausedAds: number;
    expiredAds: number;
    impressions: number;
    uniqueImpressions: number;
    clicks: number;
    ctr: number;
  };
  trend: Array<{ date: string; impressions: number; clicks: number }>;
  byPlacement: Array<{ placement: string; impressions: number; clicks: number; ctr: number }>;
  byStyle: Array<{ displayStyle: string; impressions: number; clicks: number; ctr: number }>;
  topCampaigns: Array<{
    id: string;
    title: string;
    placement: string;
    displayStyle: string;
    status: string;
    impressions: number;
    uniqueImpressions: number;
    clicks: number;
    ctr: number;
  }>;
}
