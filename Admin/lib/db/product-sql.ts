import { z } from "zod";

/** Compact projection for product grids and home feeds (omits long descriptions & private contact info). */
export const PRODUCT_CARD_SELECT = `
  p.id,
  p.title,
  p.price_etb::float AS price,
  p.currency,
  p.listing_type AS "listingType",
  p.rent_period AS "rentPeriod",
  p.availability_status AS "availabilityStatus",
  c.name AS category,
  p.category_id AS "categoryId",
  p.occasion,
  p.region,
  p.city,
  p.images,
  p.thumbnail_url AS "thumbnailUrl",
  p.condition,
  p.quantity,
  p.location,
  p.status,
  p.rejection_reason AS "rejectionReason",
  (p.status = 'active' AND p.availability_status = 'available') AS "isAvailable",
  p.rating::float AS rating,
  p.review_count AS "reviewCount",
  p.created_at AS "createdAt",
  json_build_object(
    'id', u.id,
    'fullName', u.full_name,
    'username', u.username,
    'location', u.location,
    'isVerified', u.is_verified,
    'rating', p.rating::float
  ) AS seller
`;

export const PRODUCT_PUBLIC_SELECT = `
  p.id,
  p.title,
  p.description,
  p.price_etb::float AS price,
  p.currency,
  p.listing_type AS "listingType",
  p.rent_period AS "rentPeriod",
  p.security_deposit::float AS "securityDeposit",
  p.minimum_rental_duration AS "minimumRentalDuration",
  p.maximum_rental_duration AS "maximumRentalDuration",
  p.rental_terms AS "rentalTerms",
  p.delivery_options AS "deliveryOptions",
  p.availability_status AS "availabilityStatus",
  c.name AS category,
  p.category_id AS "categoryId",
  p.occasion,
  p.region,
  p.city,
  p.sub_city AS "subCity",
  p.images,
  p.thumbnail_url AS "thumbnailUrl",
  p.sizes,
  p.colors,
  p.condition,
  p.quantity,
  p.location,
  p.status,
  p.rejection_reason AS "rejectionReason",
  (p.status = 'active' AND p.availability_status = 'available') AS "isAvailable",
  p.rating::float AS rating,
  p.review_count AS "reviewCount",
  p.views_count AS "viewsCount",
  p.created_at AS "createdAt",
  p.updated_at AS "updatedAt",
  json_build_object(
    'id', u.id,
    'fullName', u.full_name,
    'username', u.username,
    'location', u.location,
    'phone', u.phone,
    'isVerified', u.is_verified,
    'rating', p.rating::float
  ) AS seller
`;

/** Normalizes incoming listingType filters (`RENT`, `SALE`, `BUY`, `ALL`) into SQL condition. */
export function normalizeListingTypeParam(raw: string | null | undefined): "rent" | "buy" | null {
  const clean = (raw ?? "").trim().toLowerCase();
  if (!clean || clean === "all") return null;
  if (clean === "rent") return "rent";
  if (clean === "buy" || clean === "sale" || clean === "sell") return "buy";
  return null;
}

const VALID_RENT_PERIODS = ["hour", "day", "week", "month"] as const;

const baseProductMutationSchema = z.object({
  title: z.string().trim().min(2, "Title is required"),
  description: z.string().trim().min(10, "Description must be at least 10 characters"),
  categoryId: z.string().trim().min(1, "Category is required"),
  listingType: z.string().trim().min(1, "Listing type (RENT or SALE) is required"),
  price: z.coerce.number().positive("Price must be greater than 0"),
  currency: z.string().trim().default("ETB"),
  rentPeriod: z.string().trim().optional().nullable(),
  securityDeposit: z.coerce.number().min(0).optional().nullable(),
  minimumRentalDuration: z.string().trim().optional().nullable(),
  maximumRentalDuration: z.string().trim().optional().nullable(),
  rentalTerms: z.string().trim().optional().nullable(),
  deliveryOptions: z.string().trim().optional().nullable(),
  availabilityStatus: z
    .enum(["available", "unavailable", "rented"])
    .optional()
    .default("available"),
  condition: z.string().trim().optional().default("New"),
  quantity: z.coerce.number().int().min(0).optional().default(1),
  location: z.string().trim().min(2, "Location is required"),
  region: z.string().trim().optional().nullable(),
  city: z.string().trim().optional().nullable(),
  subCity: z.string().trim().optional().nullable(),
  brand: z.string().trim().optional().nullable(),
  material: z.string().trim().optional().nullable(),
  targetAudience: z.string().trim().optional().nullable(),
  productType: z.string().trim().optional().nullable(),
  sellerPhone: z.string().trim().optional().nullable(),
  sizes: z.array(z.string()).optional().default([]),
  colors: z.array(z.string()).optional().default([]),
  images: z.array(z.string()).optional().default([]),
});

export type ValidatedProductPayload =
  | {
      ok: true;
      data: {
        title: string;
        description: string;
        categoryId: string;
        listingType: "rent" | "buy";
        price: number;
        currency: string;
        rentPeriod: string | null;
        securityDeposit: number | null;
        minimumRentalDuration: string | null;
        maximumRentalDuration: string | null;
        rentalTerms: string | null;
        deliveryOptions: string;
        availabilityStatus: "available" | "unavailable" | "rented";
        condition: string;
        quantity: number;
        location: string;
        region: string | null;
        city: string | null;
        subCity: string | null;
        brand: string | null;
        material: string | null;
        targetAudience: string | null;
        productType: string | null;
        sellerPhone: string | null;
        sizes: string[];
        colors: string[];
        images: string[];
      };
    }
  | { ok: false; error: string };

/** Enforces strict server-side listing type invariants for Rent vs Sale submissions. */
export function validateProductMutation(raw: unknown): ValidatedProductPayload {
  const parsed = baseProductMutationSchema.safeParse(raw);
  if (!parsed.success) {
    return {
      ok: false,
      error: parsed.error.issues[0]?.message ?? "Invalid product payload.",
    };
  }

  const d = parsed.data;
  const lt = normalizeListingTypeParam(d.listingType);
  if (!lt) {
    return {
      ok: false,
      error: "Invalid listingType. Must be RENT or SALE (buy).",
    };
  }

  if (lt === "rent") {
    const period = (d.rentPeriod ?? "").toLowerCase();
    if (!VALID_RENT_PERIODS.includes(period as (typeof VALID_RENT_PERIODS)[number])) {
      return {
        ok: false,
        error: "Rental listings require a valid rentalPeriod (hour, day, week, or month).",
      };
    }
    if (!d.minimumRentalDuration || d.minimumRentalDuration.trim().length === 0) {
      return {
        ok: false,
        error: "Rental listings require minimumRentalDuration.",
      };
    }
    return {
      ok: true,
      data: {
        title: d.title,
        description: d.description,
        categoryId: d.categoryId,
        listingType: "rent",
        price: d.price,
        currency: d.currency,
        rentPeriod: period,
        securityDeposit: d.securityDeposit ?? null,
        minimumRentalDuration: d.minimumRentalDuration,
        maximumRentalDuration: d.maximumRentalDuration ?? null,
        rentalTerms: d.rentalTerms ?? null,
        deliveryOptions: d.deliveryOptions || "Pickup & Delivery",
        availabilityStatus: d.availabilityStatus,
        condition: d.condition || "Handcrafted",
        quantity: Math.max(1, d.quantity),
        location: d.location,
        region: d.region ?? null,
        city: d.city ?? null,
        subCity: d.subCity ?? null,
        brand: d.brand ?? null,
        material: d.material ?? null,
        targetAudience: d.targetAudience ?? null,
        productType: d.productType ?? null,
        sellerPhone: d.sellerPhone ?? null,
        sizes: d.sizes,
        colors: d.colors,
        images: d.images,
      },
    };
  }

  // SALE / BUY product: strip rental-only fields server-side so sale prices never carry rental periods.
  return {
    ok: true,
    data: {
      title: d.title,
      description: d.description,
      categoryId: d.categoryId,
      listingType: "buy",
      price: d.price,
      currency: d.currency,
      rentPeriod: null,
      securityDeposit: null,
      minimumRentalDuration: null,
      maximumRentalDuration: null,
      rentalTerms: null,
      deliveryOptions: d.deliveryOptions || "Pickup & Delivery",
      availabilityStatus: d.availabilityStatus,
      condition: d.condition || "New",
      quantity: Math.max(0, d.quantity),
      location: d.location,
      region: d.region ?? null,
      city: d.city ?? null,
      subCity: d.subCity ?? null,
      brand: d.brand ?? null,
      material: d.material ?? null,
      targetAudience: d.targetAudience ?? null,
      productType: d.productType ?? null,
      sellerPhone: d.sellerPhone ?? null,
      sizes: d.sizes,
      colors: d.colors,
      images: d.images,
    },
  };
}
