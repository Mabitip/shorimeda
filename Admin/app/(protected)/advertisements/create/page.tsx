"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import {
  ArrowLeft,
  ImagePlus,
  Palette,
  Save,
  Send,
  Sparkles,
  Trash2,
} from "lucide-react";
import { adminApiFetch } from "@/lib/api/client";
import {
  AD_STYLE_META,
  AdLivePreviewPanel,
} from "@/components/advertisements/ad-preview";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input, Textarea } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { useToast } from "@/components/ui/toast";
import type {
  AdDesignConfig,
  AdDisplayStyle,
  AdPlacement,
  AdTargetAudience,
  AdvertisementItem,
} from "@/types/admin";

const PRESETS: Record<
  string,
  {
    label: string;
    backgroundColor: string;
    textColor: string;
    buttonColor: string;
    buttonTextColor: string;
    overlayIntensity: number;
  }
> = {
  shiromeda_green_gold: {
    label: "Shiromeda Green & Gold",
    backgroundColor: "#0E4B30",
    textColor: "#FFFFFF",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    overlayIntensity: 0.45,
  },
  elegant_white: {
    label: "Elegant White",
    backgroundColor: "#FFFFFF",
    textColor: "#202820",
    buttonColor: "#0E4B30",
    buttonTextColor: "#FFFFFF",
    overlayIntensity: 0.12,
  },
  premium_dark: {
    label: "Premium Dark",
    backgroundColor: "#162920",
    textColor: "#FFFFFF",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    overlayIntensity: 0.58,
  },
  modern_minimal: {
    label: "Modern Minimal",
    backgroundColor: "#F8F9F7",
    textColor: "#202820",
    buttonColor: "#0E4B30",
    buttonTextColor: "#FFFFFF",
    overlayIntensity: 0.1,
  },
  ethiopian_heritage: {
    label: "Ethiopian Heritage",
    backgroundColor: "#FAF7F0",
    textColor: "#202820",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    overlayIntensity: 0.15,
  },
};

const QUICK_ASSETS = [
  { label: "Timket Hero", url: "/assets/images/products/timket_banner.jpg" },
  { label: "Gondar Kemis", url: "/assets/images/products/gondar_kemis.jpg" },
  { label: "Raya Kemis", url: "/assets/images/products/raya_kemis.jpg" },
  { label: "Filigree Necklace", url: "/assets/images/products/filigree_necklace.jpg" },
  { label: "Netela Shawl", url: "/assets/images/products/netela_shawl.jpg" },
];

function CreateAdvertisementForm() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const editId = searchParams.get("edit");
  const queryClient = useQueryClient();
  const { notify } = useToast();

  const [title, setTitle] = React.useState("");
  const [slogan, setSlogan] = React.useState("");
  const [description, setDescription] = React.useState("");
  const [imageUrl, setImageUrl] = React.useState(
    "/assets/images/products/timket_banner.jpg"
  );
  const [mobileImageUrl, setMobileImageUrl] = React.useState("");
  const [destinationUrl, setDestinationUrl] = React.useState("/discover");
  const [buttonText, setButtonText] = React.useState("Explore Now");
  const [displayStyle, setDisplayStyle] = React.useState<AdDisplayStyle>("hero_banner");
  const [placement, setPlacement] = React.useState<AdPlacement>("HOME_TOP");
  const [audienceType, setAudienceType] =
    React.useState<AdTargetAudience["audience"]>("all");
  const [locationsCsv, setLocationsCsv] = React.useState("");
  const [categoriesCsv, setCategoriesCsv] = React.useState("");
  const [priority, setPriority] = React.useState(10);
  const [displayOrder, setDisplayOrder] = React.useState(1);
  const [startAt, setStartAt] = React.useState("");
  const [endAt, setEndAt] = React.useState("");
  const [timezone, setTimezone] = React.useState("Africa/Addis_Ababa");
  const [uploading, setUploading] = React.useState(false);

  const [designConfig, setDesignConfig] = React.useState<AdDesignConfig>({
    presetTheme: "shiromeda_green_gold",
    textAlign: "left",
    imagePosition: "background",
    textPosition: "left",
    backgroundColor: "#0E4B30",
    textColor: "#FFFFFF",
    buttonColor: "#D99B26",
    buttonTextColor: "#1B1B1B",
    borderRadius: 16,
    overlayIntensity: 0.45,
    bannerHeight: 180,
    focalPointX: 0.5,
    focalPointY: 0.35,
    badgeText: "NEW COLLECTION",
    priceText: "",
  });

  const existingQuery = useQuery({
    queryKey: ["admin-advertisement-edit", editId],
    enabled: Boolean(editId),
    queryFn: () =>
      adminApiFetch<AdvertisementItem>(`/api/admin/advertisements/${editId}`),
  });

  React.useEffect(() => {
    const ad = existingQuery.data;
    if (!ad) return;
    setTitle(ad.title);
    setSlogan(ad.slogan);
    setDescription(ad.description);
    setImageUrl(ad.imageUrl);
    setMobileImageUrl(ad.mobileImageUrl || "");
    setDestinationUrl(ad.destinationUrl);
    setButtonText(ad.buttonText);
    setDisplayStyle(ad.displayStyle);
    setPlacement(ad.placement);
    setAudienceType(ad.targetAudience?.audience || "all");
    setLocationsCsv((ad.targetAudience?.locations || []).join(", "));
    setCategoriesCsv((ad.targetAudience?.categories || []).join(", "));
    setPriority(ad.priority);
    setDisplayOrder(ad.displayOrder);
    setStartAt(ad.startAt ? ad.startAt.slice(0, 16) : "");
    setEndAt(ad.endAt ? ad.endAt.slice(0, 16) : "");
    setTimezone(ad.timezone || "Africa/Addis_Ababa");
    if (ad.designConfig) {
      setDesignConfig((prev) => ({ ...prev, ...ad.designConfig }));
    }
  }, [existingQuery.data]);

  const handleImageUpload = async (
    file: File,
    target: "desktop" | "mobile"
  ) => {
    setUploading(true);
    try {
      const formData = new FormData();
      formData.append("file", file);
      const res = await fetch("/api/admin/advertisements/upload", {
        method: "POST",
        body: formData,
        credentials: "include",
      });
      const json = (await res.json()) as { url?: string; message?: string };
      if (!res.ok || !json.url) {
        throw new Error(json.message || "Failed to upload image");
      }
      if (target === "desktop") {
        setImageUrl(json.url);
      } else {
        setMobileImageUrl(json.url);
      }
      notify({ title: "Image uploaded & optimized", variant: "success" });
    } catch (err) {
      notify({
        title: err instanceof Error ? err.message : "Upload failed",
        variant: "error",
      });
    } finally {
      setUploading(false);
    }
  };

  const applyPreset = (presetKey: string) => {
    const p = PRESETS[presetKey];
    if (!p) return;
    setDesignConfig((prev) => ({
      ...prev,
      presetTheme: presetKey,
      backgroundColor: p.backgroundColor,
      textColor: p.textColor,
      buttonColor: p.buttonColor,
      buttonTextColor: p.buttonTextColor,
      overlayIntensity: p.overlayIntensity,
    }));
  };

  const saveMutation = useMutation({
    mutationFn: async (targetStatus: "draft" | "active") => {
      const payload = {
        title,
        slogan,
        description,
        imageUrl,
        mobileImageUrl: mobileImageUrl || null,
        destinationUrl,
        buttonText,
        displayStyle,
        designConfig,
        placement,
        targetAudience: {
          audience: audienceType,
          locations: locationsCsv
            .split(",")
            .map((s) => s.trim())
            .filter(Boolean),
          categories: categoriesCsv
            .split(",")
            .map((s) => s.trim())
            .filter(Boolean),
        },
        status: targetStatus,
        priority: Number(priority),
        displayOrder: Number(displayOrder),
        startAt: startAt ? new Date(startAt).toISOString() : null,
        endAt: endAt ? new Date(endAt).toISOString() : null,
        timezone,
      };
      if (editId) {
        return adminApiFetch<AdvertisementItem>(`/api/admin/advertisements/${editId}`, {
          method: "PATCH",
          body: JSON.stringify(payload),
        });
      }
      return adminApiFetch<AdvertisementItem>("/api/admin/advertisements", {
        method: "POST",
        body: JSON.stringify(payload),
      });
    },
    onSuccess: (saved) => {
      notify({
        title:
          saved.status === "scheduled"
            ? "Advertisement scheduled successfully"
            : saved.status === "active"
            ? "Advertisement published live"
            : "Saved as draft",
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-advertisements"] });
      router.push("/advertisements");
    },
    onError: (err: Error) => notify({ title: err.message, variant: "error" }),
  });

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <Link href="/advertisements">
            <Button variant="secondary" size="sm">
              <ArrowLeft className="mr-1.5 h-4 w-4" />
              Back
            </Button>
          </Link>
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[#202820]">
              {editId ? "Edit Advertisement" : "Create Advertisement"}
            </h1>
            <p className="text-sm text-[#737B75]">
              Customize template layout, colors, targeting, and schedule with live mobile preview.
            </p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <Button
            variant="secondary"
            loading={saveMutation.isPending}
            onClick={() => saveMutation.mutate("draft")}
          >
            <Save className="mr-1.5 h-4 w-4" />
            Save as Draft
          </Button>
          <Button
            loading={saveMutation.isPending}
            onClick={() => saveMutation.mutate("active")}
          >
            <Send className="mr-1.5 h-4 w-4" />
            {startAt && new Date(startAt).getTime() > Date.now()
              ? "Schedule Campaign"
              : "Publish Advertisement"}
          </Button>
        </div>
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.15fr_0.85fr]">
        {/* Left: Configuration Form */}
        <div className="space-y-5">
          {/* 1. Basic Content */}
          <Card>
            <CardHeader>
              <CardTitle>1. Campaign Details & Destination</CardTitle>
              <CardDescription>
                Define headline, slogan, button text, and validated destination route.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Advertisement Title *
                  </label>
                  <Input
                    value={title}
                    onChange={(e) => setTitle(e.target.value)}
                    placeholder="e.g., Timket & Wedding Kemis Collection"
                  />
                </div>
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Promotional Slogan
                  </label>
                  <Input
                    value={slogan}
                    onChange={(e) => setSlogan(e.target.value)}
                    placeholder="e.g., Handwoven Ethiopian Heritage"
                  />
                </div>
              </div>

              <div className="space-y-1.5">
                <label className="text-xs font-semibold text-[#202820]">
                  Short Description
                </label>
                <Textarea
                  rows={2}
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                  placeholder="Supporting campaign copy shown on split & product cards..."
                />
              </div>

              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Destination URL (Internal /path or HTTPS)
                  </label>
                  <Input
                    value={destinationUrl}
                    onChange={(e) => setDestinationUrl(e.target.value)}
                    placeholder="/discover?listingType=RENT"
                  />
                  <div className="flex flex-wrap gap-1 pt-1">
                    {[
                      { label: "Explore", url: "/discover" },
                      { label: "Rent", url: "/discover?listingType=RENT" },
                      { label: "Buy", url: "/discover?listingType=SALE" },
                    ].map((d) => (
                      <button
                        key={d.url}
                        type="button"
                        onClick={() => setDestinationUrl(d.url)}
                        className="rounded-md bg-[#F8F9F7] px-2 py-0.5 text-[11px] font-medium text-[#0E4B30] hover:bg-[#E9ECE9] cursor-pointer"
                      >
                        {d.label}
                      </button>
                    ))}
                  </div>
                </div>
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    CTA Button Text
                  </label>
                  <Select
                    value={buttonText}
                    onChange={(e) => setButtonText(e.target.value)}
                  >
                    <option value="Shop Now">Shop Now</option>
                    <option value="Explore Now">Explore Now</option>
                    <option value="Rent Now">Rent Now</option>
                    <option value="Buy Now">Buy Now</option>
                    <option value="Learn More">Learn More</option>
                    <option value="Discover More">Discover More</option>
                  </Select>
                </div>
              </div>
            </CardContent>
          </Card>

          {/* 2. Image Upload & Focal Point */}
          <Card>
            <CardHeader>
              <CardTitle>2. Images & Focal Positioning</CardTitle>
              <CardDescription>
                Upload JPG, PNG, or WebP (max 5 MB), pick a preset asset, and adjust image focal framing.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-2">
                  <label className="text-xs font-semibold text-[#202820]">
                    Primary Image URL *
                  </label>
                  <Input
                    value={imageUrl}
                    onChange={(e) => setImageUrl(e.target.value)}
                  />
                  <label className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-[#0E4B30] bg-white px-3 py-2 text-xs font-semibold text-[#0E4B30] hover:bg-[#0E4B30]/5">
                    <ImagePlus className="h-4 w-4" />
                    {uploading ? "Uploading..." : "Upload Primary Image"}
                    <input
                      type="file"
                      accept="image/jpeg,image/png,image/webp"
                      className="hidden"
                      onChange={(e) => {
                        const file = e.target.files?.[0];
                        if (file) handleImageUpload(file, "desktop");
                      }}
                    />
                  </label>
                </div>

                <div className="space-y-2">
                  <label className="text-xs font-semibold text-[#202820]">
                    Mobile-Specific Image (Optional)
                  </label>
                  <Input
                    value={mobileImageUrl}
                    onChange={(e) => setMobileImageUrl(e.target.value)}
                    placeholder="Optional mobile crop URL"
                  />
                  <div className="flex items-center gap-2">
                    <label className="inline-flex cursor-pointer items-center gap-2 rounded-xl border border-[#E5E9E5] bg-[#F8F9F7] px-3 py-2 text-xs font-semibold text-[#202820] hover:bg-[#EFF2EE]">
                      <ImagePlus className="h-4 w-4" />
                      Upload Mobile Image
                      <input
                        type="file"
                        accept="image/jpeg,image/png,image/webp"
                        className="hidden"
                        onChange={(e) => {
                          const file = e.target.files?.[0];
                          if (file) handleImageUpload(file, "mobile");
                        }}
                      />
                    </label>
                    {mobileImageUrl ? (
                      <Button
                        variant="ghost"
                        size="sm"
                        onClick={() => setMobileImageUrl("")}
                      >
                        <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
                      </Button>
                    ) : null}
                  </div>
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-1.5">
                <span className="text-[11px] font-medium text-[#737B75]">
                  Quick Assets:
                </span>
                {QUICK_ASSETS.map((a) => (
                  <button
                    key={a.url}
                    type="button"
                    onClick={() => setImageUrl(a.url)}
                    className="rounded-lg border border-[#E5E9E5] bg-[#F8F9F7] px-2.5 py-1 text-[11px] font-medium text-[#202820] hover:border-[#0E4B30] cursor-pointer"
                  >
                    {a.label}
                  </button>
                ))}
              </div>

              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-1">
                  <label className="text-xs font-medium text-[#737B75]">
                    Focal Point Horizontal ({Math.round((designConfig.focalPointX ?? 0.5) * 100)}%)
                  </label>
                  <input
                    type="range"
                    min={0}
                    max={1}
                    step={0.05}
                    value={designConfig.focalPointX ?? 0.5}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        focalPointX: Number(e.target.value),
                      }))
                    }
                    className="w-full accent-[#0E4B30]"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-xs font-medium text-[#737B75]">
                    Focal Point Vertical ({Math.round((designConfig.focalPointY ?? 0.5) * 100)}%)
                  </label>
                  <input
                    type="range"
                    min={0}
                    max={1}
                    step={0.05}
                    value={designConfig.focalPointY ?? 0.5}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        focalPointY: Number(e.target.value),
                      }))
                    }
                    className="w-full accent-[#0E4B30]"
                  />
                </div>
              </div>
            </CardContent>
          </Card>

          {/* 3. Display Style & Design Customization */}
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <Palette className="h-4 w-4 text-[#0E4B30]" />
                3. Display Style & Theme Customization
              </CardTitle>
              <CardDescription>
                Choose one of 8 structurally distinct visual templates and tune colors safely.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-2 sm:grid-cols-2">
                {AD_STYLE_META.map((s) => (
                  <button
                    key={s.id}
                    type="button"
                    onClick={() => setDisplayStyle(s.id)}
                    className={`rounded-xl border p-3 text-left transition-colors cursor-pointer ${
                      displayStyle === s.id
                        ? "border-[#0E4B30] bg-[#0E4B30]/5"
                        : "border-[#E5E9E5] bg-white hover:bg-[#F8F9F7]"
                    }`}
                  >
                    <p className="text-xs font-bold text-[#202820]">{s.label}</p>
                    <p className="mt-0.5 text-[11px] text-[#737B75]">{s.summary}</p>
                  </button>
                ))}
              </div>

              <div className="space-y-1.5">
                <label className="text-xs font-semibold text-[#202820]">
                  Preset Brand Themes
                </label>
                <div className="flex flex-wrap gap-2">
                  {Object.entries(PRESETS).map(([key, p]) => (
                    <button
                      key={key}
                      type="button"
                      onClick={() => applyPreset(key)}
                      className={`inline-flex items-center gap-1.5 rounded-xl border px-3 py-1.5 text-xs font-medium cursor-pointer ${
                        designConfig.presetTheme === key
                          ? "border-[#0E4B30] bg-[#0E4B30] text-white"
                          : "border-[#E5E9E5] bg-white text-[#202820]"
                      }`}
                    >
                      <span
                        className="h-3 w-3 rounded-full border border-black/15"
                        style={{ backgroundColor: p.backgroundColor }}
                      />
                      {p.label}
                    </button>
                  ))}
                </div>
              </div>

              <div className="grid gap-3 sm:grid-cols-4">
                <div className="space-y-1">
                  <label className="text-[11px] font-semibold text-[#737B75]">
                    Background
                  </label>
                  <Input
                    type="color"
                    value={designConfig.backgroundColor || "#0E4B30"}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        backgroundColor: e.target.value,
                      }))
                    }
                    className="h-10 p-1"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-[11px] font-semibold text-[#737B75]">
                    Text Color
                  </label>
                  <Input
                    type="color"
                    value={designConfig.textColor || "#FFFFFF"}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        textColor: e.target.value,
                      }))
                    }
                    className="h-10 p-1"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-[11px] font-semibold text-[#737B75]">
                    CTA Button
                  </label>
                  <Input
                    type="color"
                    value={designConfig.buttonColor || "#D99B26"}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        buttonColor: e.target.value,
                      }))
                    }
                    className="h-10 p-1"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-[11px] font-semibold text-[#737B75]">
                    CTA Text
                  </label>
                  <Input
                    type="color"
                    value={designConfig.buttonTextColor || "#1B1B1B"}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        buttonTextColor: e.target.value,
                      }))
                    }
                    className="h-10 p-1"
                  />
                </div>
              </div>

              <div className="grid gap-3 sm:grid-cols-3">
                <div className="space-y-1">
                  <label className="text-xs font-semibold text-[#202820]">
                    Text Alignment
                  </label>
                  <Select
                    value={designConfig.textAlign || "left"}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        textAlign: e.target.value as AdDesignConfig["textAlign"],
                      }))
                    }
                  >
                    <option value="left">Left</option>
                    <option value="center">Center</option>
                    <option value="right">Right</option>
                  </Select>
                </div>
                <div className="space-y-1">
                  <label className="text-xs font-semibold text-[#202820]">
                    Image Position
                  </label>
                  <Select
                    value={designConfig.imagePosition || "background"}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        imagePosition: e.target.value as AdDesignConfig["imagePosition"],
                      }))
                    }
                  >
                    <option value="background">Background</option>
                    <option value="left">Left</option>
                    <option value="right">Right</option>
                    <option value="top">Top</option>
                  </Select>
                </div>
                <div className="space-y-1">
                  <label className="text-xs font-semibold text-[#202820]">
                    Badge Text
                  </label>
                  <Input
                    value={designConfig.badgeText || ""}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        badgeText: e.target.value,
                      }))
                    }
                    placeholder="e.g., TIMKET SPECIAL"
                  />
                </div>
              </div>

              <div className="grid gap-4 sm:grid-cols-3">
                <div className="space-y-1">
                  <label className="text-xs font-medium text-[#737B75]">
                    Border Radius ({designConfig.borderRadius ?? 16}px)
                  </label>
                  <input
                    type="range"
                    min={4}
                    max={28}
                    value={designConfig.borderRadius ?? 16}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        borderRadius: Number(e.target.value),
                      }))
                    }
                    className="w-full accent-[#0E4B30]"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-xs font-medium text-[#737B75]">
                    Overlay Intensity ({Math.round((designConfig.overlayIntensity ?? 0.45) * 100)}%)
                  </label>
                  <input
                    type="range"
                    min={0}
                    max={0.85}
                    step={0.05}
                    value={designConfig.overlayIntensity ?? 0.45}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        overlayIntensity: Number(e.target.value),
                      }))
                    }
                    className="w-full accent-[#0E4B30]"
                  />
                </div>
                <div className="space-y-1">
                  <label className="text-xs font-medium text-[#737B75]">
                    Banner Height ({designConfig.bannerHeight ?? 180}px)
                  </label>
                  <input
                    type="range"
                    min={110}
                    max={260}
                    step={4}
                    value={designConfig.bannerHeight ?? 180}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        bannerHeight: Number(e.target.value),
                      }))
                    }
                    className="w-full accent-[#0E4B30]"
                  />
                </div>
              </div>

              {displayStyle === "product_promo" ? (
                <div className="space-y-1">
                  <label className="text-xs font-semibold text-[#202820]">
                    Price / Discount Label (Product Promotion)
                  </label>
                  <Input
                    value={designConfig.priceText || ""}
                    onChange={(e) =>
                      setDesignConfig((prev) => ({
                        ...prev,
                        priceText: e.target.value,
                      }))
                    }
                    placeholder="e.g., 1,500 ETB / day or 15% OFF"
                  />
                </div>
              ) : null}
            </CardContent>
          </Card>

          {/* 4. Placement, Targeting & Scheduling */}
          <Card>
            <CardHeader>
              <CardTitle>4. Placement, Audience & Scheduling</CardTitle>
              <CardDescription>
                Choose where the ad appears, target audience segments, and automatic start/end times.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    App Placement
                  </label>
                  <Select
                    value={placement}
                    onChange={(e) => setPlacement(e.target.value as AdPlacement)}
                  >
                    <option value="HOME_TOP">Home Top Banner</option>
                    <option value="HOME_PROMO">Home Promotional Section</option>
                    <option value="BETWEEN_LISTINGS">Between Product Listings</option>
                    <option value="RENT_SECTION">Rent Section</option>
                    <option value="BUY_SECTION">Buy Section</option>
                    <option value="EXPLORE_SECTION">Explore Section</option>
                    <option value="CATEGORY_PAGE">Category Pages</option>
                    <option value="DISCOVERY_SECTION">Discovery Section</option>
                    <option value="SEARCH_RESULTS">Search Results</option>
                  </Select>
                </div>

                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Target Audience
                  </label>
                  <Select
                    value={audienceType}
                    onChange={(e) =>
                      setAudienceType(
                        e.target.value as AdTargetAudience["audience"]
                      )
                    }
                  >
                    <option value="all">All Users</option>
                    <option value="registered">Registered Users</option>
                    <option value="guest">Guest Users</option>
                    <option value="buyers">Buyers</option>
                    <option value="vendors">Vendors / Artisans</option>
                    <option value="rental_interested">Rental Interested</option>
                    <option value="sale_interested">Sale Interested</option>
                    <option value="locations">Specific Locations</option>
                    <option value="categories">Category Interests</option>
                  </Select>
                </div>
              </div>

              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Target Locations (comma-separated, optional)
                  </label>
                  <Input
                    value={locationsCsv}
                    onChange={(e) => setLocationsCsv(e.target.value)}
                    placeholder="Addis Ababa, Gondar, Hawassa"
                  />
                </div>
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Target Categories (comma-separated, optional)
                  </label>
                  <Input
                    value={categoriesCsv}
                    onChange={(e) => setCategoriesCsv(e.target.value)}
                    placeholder="Habesha Kemis, Jewelry"
                  />
                </div>
              </div>

              <div className="grid gap-4 sm:grid-cols-3">
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Start Date & Time
                  </label>
                  <Input
                    type="datetime-local"
                    value={startAt}
                    onChange={(e) => setStartAt(e.target.value)}
                  />
                </div>
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    End Date & Time
                  </label>
                  <Input
                    type="datetime-local"
                    value={endAt}
                    onChange={(e) => setEndAt(e.target.value)}
                  />
                </div>
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Timezone
                  </label>
                  <Select
                    value={timezone}
                    onChange={(e) => setTimezone(e.target.value)}
                  >
                    <option value="Africa/Addis_Ababa">Africa/Addis_Ababa (EAT)</option>
                    <option value="UTC">UTC</option>
                  </Select>
                </div>
              </div>

              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Priority (Higher shows first)
                  </label>
                  <Input
                    type="number"
                    min={0}
                    max={100}
                    value={priority}
                    onChange={(e) => setPriority(Number(e.target.value))}
                  />
                </div>
                <div className="space-y-1.5">
                  <label className="text-xs font-semibold text-[#202820]">
                    Display Order
                  </label>
                  <Input
                    type="number"
                    min={0}
                    max={1000}
                    value={displayOrder}
                    onChange={(e) => setDisplayOrder(Number(e.target.value))}
                  />
                </div>
              </div>
            </CardContent>
          </Card>
        </div>

        {/* Right: Sticky Live Multi-Context Preview */}
        <div className="xl:sticky xl:top-20 xl:self-start space-y-4">
          <AdLivePreviewPanel
            title={title}
            slogan={slogan}
            description={description}
            imageUrl={imageUrl}
            buttonText={buttonText}
            displayStyle={displayStyle}
            designConfig={designConfig}
            placement={placement}
          />
          <Card>
            <CardContent className="flex items-start gap-2.5 p-4 text-xs text-[#737B75]">
              <Sparkles className="mt-0.5 h-4 w-4 shrink-0 text-[#D99B26]" />
              <p>
                Backend validation automatically prevents unreadable color contrast,
                unsafe redirect schemes, and auto-activates/expires campaigns by timestamp.
              </p>
            </CardContent>
          </Card>
        </div>
      </div>
    </div>
  );
}

export default function CreateAdvertisementPage() {
  return (
    <React.Suspense
      fallback={
        <div className="py-12 text-center text-sm text-[#737B75]">
          Loading advertisement studio...
        </div>
      }
    >
      <CreateAdvertisementForm />
    </React.Suspense>
  );
}
