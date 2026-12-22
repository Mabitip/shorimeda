"use client";

import * as React from "react";
import { ArrowRight, Sparkles, Tag, X } from "lucide-react";
import type { AdDesignConfig, AdDisplayStyle } from "@/types/admin";

export interface AdPreviewProps {
  title: string;
  slogan: string;
  description?: string;
  imageUrl: string;
  buttonText: string;
  displayStyle: AdDisplayStyle;
  designConfig: AdDesignConfig;
  placement?: string;
}

export const AD_STYLE_META: Array<{
  id: AdDisplayStyle;
  label: string;
  summary: string;
}> = [
  { id: "hero_banner", label: "Style 1 · Premium Hero Banner", summary: "Large image + overlaid headline, slogan & bold CTA" },
  { id: "minimal_banner", label: "Style 2 · Minimal Image Banner", summary: "Full-width clean photography with minimal caption" },
  { id: "split_card", label: "Style 3 · Split Image & Text", summary: "Side-by-side image and editorial copy card" },
  { id: "compact_card", label: "Style 4 · Compact Promotional Card", summary: "Sleek horizontal tile for feeds & between listings" },
  { id: "full_campaign_banner", label: "Style 5 · Full-Width Campaign", summary: "Bold seasonal campaign showcase with centered CTA" },
  { id: "category_promo", label: "Style 6 · Category Promotion", summary: "Cultural category spotlight linking to collections" },
  { id: "product_promo", label: "Style 7 · Product Promotion", summary: "Featured item frame with price/offer tag" },
  { id: "floating_card", label: "Style 8 · Floating Promotional Card", summary: "Non-obstructive dismissible floating strip" },
];

export function AdTemplateRenderer({
  title,
  slogan,
  description,
  imageUrl,
  buttonText,
  displayStyle,
  designConfig,
}: AdPreviewProps) {
  const bg = designConfig.backgroundColor || "#0E4B30";
  const fg = designConfig.textColor || "#FFFFFF";
  const btnBg = designConfig.buttonColor || "#D99B26";
  const btnFg = designConfig.buttonTextColor || "#1B1B1B";
  const radius = designConfig.borderRadius ?? 16;
  const overlay = designConfig.overlayIntensity ?? 0.45;
  const height = designConfig.bannerHeight ?? 172;
  const align = designConfig.textAlign ?? "left";
  const focalX = Math.round((designConfig.focalPointX ?? 0.5) * 100);
  const focalY = Math.round((designConfig.focalPointY ?? 0.5) * 100);
  const objPos = `${focalX}% ${focalY}%`;
  const badge = designConfig.badgeText || "SHIROMEDA";
  const priceText = designConfig.priceText || "";
  const imgSrc = imageUrl || "/assets/images/products/timket_banner.jpg";

  const alignClass =
    align === "center"
      ? "items-center text-center"
      : align === "right"
      ? "items-end text-right"
      : "items-start text-left";

  if (displayStyle === "minimal_banner") {
    return (
      <div
        className="relative w-full overflow-hidden border border-[#E5E9E5]"
        style={{ borderRadius: radius, height: Math.max(120, height - 20) }}
      >
        <img
          src={imgSrc}
          alt={title}
          className="h-full w-full object-cover"
          style={{ objectPosition: objPos }}
        />
        <div
          className="absolute inset-0"
          style={{
            background: `linear-gradient(to top, rgba(0,0,0,${Math.max(0.25, overlay)}), transparent 60%)`,
          }}
        />
        <div className="absolute inset-x-3 bottom-3 flex items-center justify-between gap-2">
          <div className="min-w-0">
            <p className="truncate text-sm font-semibold text-white drop-shadow">
              {title || "Minimal Promotional Banner"}
            </p>
            {slogan ? (
              <p className="truncate text-xs text-white/85">{slogan}</p>
            ) : null}
          </div>
          <span
            className="shrink-0 rounded-full px-3 py-1 text-[11px] font-semibold shadow-sm"
            style={{ backgroundColor: btnBg, color: btnFg }}
          >
            {buttonText || "Shop"}
          </span>
        </div>
      </div>
    );
  }

  if (displayStyle === "split_card") {
    const imgRight = designConfig.imagePosition === "right";
    return (
      <div
        className="flex w-full overflow-hidden border border-[#E5E9E5] shadow-xs"
        style={{
          backgroundColor: bg,
          color: fg,
          borderRadius: radius,
          minHeight: Math.max(132, height - 16),
          flexDirection: imgRight ? "row" : "row-reverse",
        }}
      >
        <div className={`flex flex-1 flex-col justify-center gap-1.5 p-4 ${alignClass}`}>
          {badge ? (
            <span className="inline-flex w-fit items-center gap-1 rounded-full bg-[#D99B26]/20 px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider text-[#D99B26]">
              <Sparkles className="h-2.5 w-2.5" />
              {badge}
            </span>
          ) : null}
          <h4 className="line-clamp-2 text-sm font-bold leading-snug">
            {title || "Split Feature Campaign"}
          </h4>
          <p className="line-clamp-2 text-xs opacity-80">
            {slogan || description || "Authentic Ethiopian craftsmanship curated for you."}
          </p>
          <span
            className="mt-1 inline-flex w-fit items-center gap-1 rounded-lg px-3 py-1.5 text-xs font-semibold"
            style={{ backgroundColor: btnBg, color: btnFg }}
          >
            {buttonText || "Explore"}
            <ArrowRight className="h-3 w-3" />
          </span>
        </div>
        <div className="w-[42%] shrink-0 overflow-hidden bg-[#F8F9F7]">
          <img
            src={imgSrc}
            alt={title}
            className="h-full w-full object-cover"
            style={{ objectPosition: objPos }}
          />
        </div>
      </div>
    );
  }

  if (displayStyle === "compact_card") {
    return (
      <div
        className="flex w-full items-center gap-3 overflow-hidden border border-[#E5E9E5] p-2.5 shadow-xs"
        style={{ backgroundColor: bg, color: fg, borderRadius: radius }}
      >
        <img
          src={imgSrc}
          alt={title}
          className="h-16 w-20 shrink-0 rounded-xl object-cover"
          style={{ objectPosition: objPos }}
        />
        <div className="min-w-0 flex-1">
          <p className="truncate text-xs font-bold">
            {title || "Compact Promo Card"}
          </p>
          <p className="line-clamp-1 text-[11px] opacity-80">
            {slogan || "Limited-time Ethiopian heritage collection"}
          </p>
        </div>
        <span
          className="shrink-0 rounded-lg px-2.5 py-1.5 text-[11px] font-semibold"
          style={{ backgroundColor: btnBg, color: btnFg }}
        >
          {buttonText || "View"}
        </span>
      </div>
    );
  }

  if (displayStyle === "full_campaign_banner") {
    return (
      <div
        className="relative flex w-full flex-col justify-center overflow-hidden border border-[#E5E9E5] px-5 py-5"
        style={{
          backgroundColor: bg,
          color: fg,
          borderRadius: radius,
          minHeight: Math.max(156, height),
        }}
      >
        <img
          src={imgSrc}
          alt={title}
          className="absolute inset-0 h-full w-full object-cover"
          style={{ objectPosition: objPos }}
        />
        <div
          className="absolute inset-0"
          style={{ backgroundColor: bg, opacity: Math.max(0.45, overlay) }}
        />
        <div className={`relative z-10 flex flex-col gap-2 ${alignClass}`}>
          {badge ? (
            <span className="rounded-md bg-white/15 px-2.5 py-0.5 text-[10px] font-bold uppercase tracking-widest text-[#D99B26] backdrop-blur-xs">
              {badge}
            </span>
          ) : null}
          <h3 className="text-lg font-extrabold tracking-tight" style={{ color: fg }}>
            {title || "Full-Width Seasonal Campaign"}
          </h3>
          {slogan ? (
            <p className="max-w-md text-xs opacity-90" style={{ color: fg }}>
              {slogan}
            </p>
          ) : null}
          <span
            className="mt-1 inline-flex w-fit items-center gap-1.5 rounded-xl px-4 py-2 text-xs font-bold shadow-sm"
            style={{ backgroundColor: btnBg, color: btnFg }}
          >
            {buttonText || "Discover More"}
            <ArrowRight className="h-3.5 w-3.5" />
          </span>
        </div>
      </div>
    );
  }

  if (displayStyle === "category_promo") {
    return (
      <div
        className="flex w-full items-center gap-3 overflow-hidden border-2 border-[#D99B26]/40 p-3 shadow-xs"
        style={{ backgroundColor: bg, color: fg, borderRadius: radius }}
      >
        <div className="relative h-20 w-20 shrink-0 overflow-hidden rounded-xl border border-[#D99B26]/30">
          <img
            src={imgSrc}
            alt={title}
            className="h-full w-full object-cover"
            style={{ objectPosition: objPos }}
          />
        </div>
        <div className="min-w-0 flex-1 space-y-1">
          <span className="inline-flex items-center gap-1 text-[10px] font-bold uppercase tracking-wider text-[#D99B26]">
            <Tag className="h-2.5 w-2.5" />
            {badge || "Category Spotlight"}
          </span>
          <h4 className="truncate text-sm font-bold">{title || "Habesha Kemis"}</h4>
          <p className="line-clamp-2 text-[11px] opacity-80">
            {slogan || "Curated handwoven pieces across Ethiopia"}
          </p>
        </div>
        <span
          className="shrink-0 rounded-xl px-3 py-2 text-xs font-semibold"
          style={{ backgroundColor: btnBg, color: btnFg }}
        >
          {buttonText || "Browse"}
        </span>
      </div>
    );
  }

  if (displayStyle === "product_promo") {
    return (
      <div
        className="flex w-full overflow-hidden border border-[#E5E9E5] shadow-xs"
        style={{ backgroundColor: bg, color: fg, borderRadius: radius }}
      >
        <div className="relative w-28 shrink-0 bg-[#F8F9F7]">
          <img
            src={imgSrc}
            alt={title}
            className="h-full w-full object-cover"
            style={{ objectPosition: objPos }}
          />
          {priceText ? (
            <span className="absolute bottom-2 left-2 rounded-md bg-[#0E4B30] px-2 py-0.5 text-[10px] font-bold text-white shadow">
              {priceText}
            </span>
          ) : null}
        </div>
        <div className="flex flex-1 flex-col justify-between p-3">
          <div>
            <span className="text-[10px] font-bold uppercase tracking-wider text-[#D99B26]">
              {badge || "Featured Product"}
            </span>
            <h4 className="mt-0.5 line-clamp-1 text-sm font-bold">
              {title || "Royal Handwoven Kemis"}
            </h4>
            <p className="mt-0.5 line-clamp-2 text-xs opacity-80">
              {slogan || description || "Verified artisan creation available now."}
            </p>
          </div>
          <div className="mt-2 flex items-center justify-between">
            <span className="text-xs font-bold text-[#D99B26]">
              {priceText || "Special Offer"}
            </span>
            <span
              className="rounded-lg px-3 py-1 text-[11px] font-semibold"
              style={{ backgroundColor: btnBg, color: btnFg }}
            >
              {buttonText || "Buy Now"}
            </span>
          </div>
        </div>
      </div>
    );
  }

  if (displayStyle === "floating_card") {
    return (
      <div
        className="flex w-full items-center gap-2.5 border border-[#D99B26]/50 px-3 py-2 shadow-lg"
        style={{ backgroundColor: bg, color: fg, borderRadius: Math.min(20, radius) }}
      >
        <img
          src={imgSrc}
          alt={title}
          className="h-10 w-10 shrink-0 rounded-lg object-cover"
          style={{ objectPosition: objPos }}
        />
        <div className="min-w-0 flex-1">
          <p className="truncate text-xs font-bold">{title || "Seasonal Offer"}</p>
          <p className="truncate text-[10px] opacity-80">{slogan || "Tap to view campaign"}</p>
        </div>
        <span
          className="shrink-0 rounded-full px-2.5 py-1 text-[10px] font-bold"
          style={{ backgroundColor: btnBg, color: btnFg }}
        >
          {buttonText || "Open"}
        </span>
        <span className="rounded-full p-1 opacity-70">
          <X className="h-3.5 w-3.5" />
        </span>
      </div>
    );
  }

  // Default: hero_banner
  return (
    <div
      className="relative flex w-full flex-col justify-end overflow-hidden border border-[#E5E9E5] p-4 shadow-sm"
      style={{
        backgroundColor: bg,
        color: fg,
        borderRadius: radius,
        height: Math.max(150, height),
      }}
    >
      <img
        src={imgSrc}
        alt={title}
        className="absolute inset-0 h-full w-full object-cover"
        style={{ objectPosition: objPos }}
      />
      <div
        className="absolute inset-0"
        style={{
          background: `linear-gradient(100deg, ${bg} ${Math.round(overlay * 95)}%, transparent 100%)`,
        }}
      />
      <div className={`relative z-10 flex max-w-[82%] flex-col gap-1.5 ${alignClass}`}>
        {badge ? (
          <span className="inline-flex w-fit items-center rounded-full bg-[#D99B26] px-2.5 py-0.5 text-[10px] font-extrabold uppercase tracking-wider text-[#1B1B1B]">
            {badge}
          </span>
        ) : null}
        <h3 className="line-clamp-2 text-base font-bold leading-tight" style={{ color: fg }}>
          {title || "Timket Heritage Collection"}
        </h3>
        {slogan ? (
          <p className="line-clamp-2 text-xs opacity-90" style={{ color: fg }}>
            {slogan}
          </p>
        ) : null}
        <span
          className="mt-1 inline-flex w-fit items-center gap-1 rounded-xl px-3.5 py-1.5 text-xs font-bold shadow"
          style={{ backgroundColor: btnBg, color: btnFg }}
        >
          {buttonText || "Explore Now"}
          <ArrowRight className="h-3 w-3" />
        </span>
      </div>
    </div>
  );
}

export function AdLivePreviewPanel(props: AdPreviewProps) {
  const [contextTab, setContextTab] = React.useState<
    "mobile" | "home" | "rent" | "buy" | "explore" | "compare"
  >("mobile");

  return (
    <div className="space-y-3 rounded-2xl border border-[#E5E9E5] bg-[#F8F9F7] p-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <span className="text-xs font-semibold uppercase tracking-wider text-[#0E4B30]">
          Live Marketplace Preview
        </span>
        <div className="flex flex-wrap gap-1">
          {[
            { id: "mobile", label: "Mobile Frame" },
            { id: "home", label: "Home" },
            { id: "rent", label: "Rent Page" },
            { id: "buy", label: "Buy Page" },
            { id: "explore", label: "Explore" },
            { id: "compare", label: "Compare All 8" },
          ].map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => setContextTab(tab.id as typeof contextTab)}
              className={`rounded-lg px-2.5 py-1 text-[11px] font-medium transition-colors cursor-pointer ${
                contextTab === tab.id
                  ? "bg-[#0E4B30] text-white"
                  : "bg-white text-[#737B75] hover:text-[#202820]"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      {contextTab === "compare" ? (
        <div className="grid gap-3 md:grid-cols-2">
          {AD_STYLE_META.map((s) => (
            <div key={s.id} className="space-y-1.5 rounded-xl bg-white p-2.5 border border-[#E9ECE9]">
              <p className="text-[11px] font-semibold text-[#0E4B30]">{s.label}</p>
              <AdTemplateRenderer {...props} displayStyle={s.id} />
            </div>
          ))}
        </div>
      ) : (
        <div className="mx-auto max-w-[360px] rounded-[28px] border-[6px] border-[#202820] bg-white p-3 shadow-md">
          <div className="mb-2.5 flex items-center justify-between border-b border-[#E9ECE9] pb-2">
            <div className="flex items-center gap-1.5">
              <img
                src="/logos/shiromeda-mark.png"
                alt="Shiromeda"
                className="h-5 w-5 rounded"
              />
              <span className="text-xs font-bold text-[#0E4B30]">Shiromeda</span>
            </div>
            <span className="rounded-full bg-[#F8F9F7] px-2 py-0.5 text-[10px] font-medium text-[#737B75]">
              {contextTab === "rent"
                ? "Rent Mode"
                : contextTab === "buy"
                ? "Buy Mode"
                : contextTab === "explore"
                ? "Explore All"
                : "Home Feed"}
            </span>
          </div>

          {contextTab === "rent" || contextTab === "buy" ? (
            <div className="mb-2.5 flex gap-1.5 rounded-xl bg-[#F8F9F7] p-1">
              <span
                className={`flex-1 rounded-lg py-1 text-center text-[11px] font-semibold ${
                  contextTab === "rent" ? "bg-[#0E4B30] text-white" : "text-[#737B75]"
                }`}
              >
                Rent
              </span>
              <span
                className={`flex-1 rounded-lg py-1 text-center text-[11px] font-semibold ${
                  contextTab === "buy" ? "bg-[#0E4B30] text-white" : "text-[#737B75]"
                }`}
              >
                Buy
              </span>
            </div>
          ) : null}

          <AdTemplateRenderer {...props} />

          <div className="mt-3 grid grid-cols-2 gap-2 opacity-60">
            <div className="h-20 rounded-xl border border-[#E9ECE9] bg-[#F8F9F7]" />
            <div className="h-20 rounded-xl border border-[#E9ECE9] bg-[#F8F9F7]" />
          </div>
        </div>
      )}
    </div>
  );
}
