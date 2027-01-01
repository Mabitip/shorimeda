import { z } from "zod";

export const adminLoginSchema = z.object({
  email: z.string().trim().email("Enter a valid administrator email"),
  password: z.string().min(6, "Password is required"),
  rememberSession: z.boolean(),
});
export type AdminLoginInput = z.infer<typeof adminLoginSchema>;

export const forgotPasswordSchema = z.object({
  email: z.string().trim().email("Enter a valid administrator email"),
});
export type ForgotPasswordInput = z.infer<typeof forgotPasswordSchema>;

export const resetPasswordSchema = z
  .object({
    email: z.string().trim().email("Valid email required"),
    otp: z.string().trim().regex(/^\d{6}$/, "6-digit OTP is required"),
    newPassword: z
      .string()
      .min(8, "Password must be at least 8 characters")
      .regex(/[A-Z]/, "Include an uppercase letter")
      .regex(/[0-9]/, "Include a number"),
    confirmPassword: z.string(),
  })
  .refine((d) => d.newPassword === d.confirmPassword, {
    message: "Passwords do not match",
    path: ["confirmPassword"],
  });
export type ResetPasswordInput = z.infer<typeof resetPasswordSchema>;

export const createUserSchema = z.object({
  fullName: z.string().trim().min(2, "Full name is required"),
  email: z.string().trim().email("Valid email required"),
  phone: z.string().trim().min(9, "Valid Ethiopian phone required"),
  password: z.string().min(8, "Minimum 8 characters"),
  location: z.string().trim().optional(),
});
export type CreateUserInput = z.infer<typeof createUserSchema>;

export const updateUserSchema = z.object({
  fullName: z.string().trim().min(2, "Full name is required"),
  email: z.string().trim().email("Valid email required"),
  phone: z.string().trim().min(9, "Valid phone required"),
  location: z.string().trim().optional(),
  status: z.enum(["active", "suspended", "pending", "deactivated"]),
  adminNotes: z.string().optional(),
});
export type UpdateUserInput = z.infer<typeof updateUserSchema>;

export const productFormSchema = z.object({
  title: z.string().trim().min(2, "Product title is required"),
  description: z.string().trim().min(10, "Description must be at least 10 chars"),
  priceEtb: z.coerce.number().positive("Price must be positive"),
  listingType: z.enum(["buy", "rent"]),
  rentPeriod: z.string().trim().optional(),
  securityDeposit: z.coerce.number().min(0).optional(),
  minimumRentalDuration: z.string().trim().optional(),
  rentalTerms: z.string().trim().optional(),
  deliveryOptions: z.string().trim().optional(),
  categoryId: z.string().min(1, "Category is required"),
  condition: z.string().min(1, "Condition is required"),
  location: z.string().trim().min(2, "Location is required"),
  quantity: z.coerce.number().int().min(0),
  status: z.enum([
    "draft",
    "pending",
    "active",
    "rejected",
    "sold",
    "expired",
    "suspended",
  ]),
});
export type ProductFormInput = z.infer<typeof productFormSchema>;

export const rejectProductSchema = z.object({
  reason: z.string().trim().min(5, "Provide a clear rejection reason"),
});
export type RejectProductInput = z.infer<typeof rejectProductSchema>;

export const categorySchema = z.object({
  name: z.string().trim().min(2, "Category name is required"),
  slug: z.string().trim().min(2, "Slug is required"),
  nameAm: z.string().trim().optional(),
  nameOm: z.string().trim().optional(),
  nameTi: z.string().trim().optional(),
  icon: z.string().trim().optional(),
  imageUrl: z.string().trim().optional(),
  parentId: z.string().nullable().optional(),
  sortOrder: z.coerce.number().int().min(0),
  isActive: z.boolean(),
});
export type CategoryInput = z.infer<typeof categorySchema>;

export const walletAdjustmentSchema = z.object({
  userId: z.string().min(1, "Select a user"),
  type: z.enum(["manual_credit", "manual_debit"]),
  amountEtb: z.coerce.number().positive("Amount must be greater than 0"),
  reason: z.string().trim().min(5, "Audit reason is required"),
});
export type WalletAdjustmentInput = z.infer<typeof walletAdjustmentSchema>;

export const postingFeeSchema = z.object({
  dailyFreeLimit: z.coerce.number().int().min(0).max(50),
  additionalPostFeeEtb: z.coerce.number().min(0),
  currency: z.string().min(1),
  effectiveDate: z.string().optional(),
});
export type PostingFeeInput = z.infer<typeof postingFeeSchema>;

export const locationSchema = z.object({
  name: z.string().trim().min(2, "Location name is required"),
  level: z.enum(["region", "city", "town", "sub_city", "neighborhood"]),
  parentId: z.string().nullable().optional(),
  isActive: z.boolean(),
});
export type LocationInput = z.infer<typeof locationSchema>;

export const notificationSendSchema = z.object({
  title: z.string().trim().min(2, "Title is required"),
  message: z.string().trim().min(4, "Message is required"),
  type: z.enum([
    "announcement",
    "product",
    "wallet",
    "promotional",
    "individual",
    "order",
    "system",
  ]),
  audience: z.enum([
    "all_users",
    "buyers",
    "renters",
    "vendors",
    "rental_vendors",
    "sale_vendors",
    "selected_users",
    "single_user",
  ]),
  targetUserIdsRaw: z.string().optional(),
  locationFilter: z.string().optional(),
  accountStatusFilter: z.string().optional(),
  deepLink: z.string().optional(),
  imageUrl: z.string().optional(),
  priority: z.enum(["low", "normal", "high", "urgent"]).optional(),
  scheduledAt: z.string().optional(),
  expiresAt: z.string().optional(),
  recurrenceRule: z.enum(["none", "daily", "weekly", "monthly"]).optional(),
});
export type NotificationSendInput = z.infer<typeof notificationSendSchema>;

export const adminAccountSchema = z.object({
  fullName: z.string().trim().min(2, "Full name is required"),
  email: z.string().trim().email("Valid email required"),
  password: z
    .string()
    .min(10, "Minimum 10 characters for admin password")
    .optional()
    .or(z.literal("")),
  role: z.enum([
    "super_admin",
    "administrator",
    "product_manager",
    "customer_support",
    "finance_manager",
    "content_manager",
  ]),
  status: z.enum(["active", "suspended"]),
});
export type AdminAccountInput = z.infer<typeof adminAccountSchema>;
