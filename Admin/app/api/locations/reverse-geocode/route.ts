import { NextRequest, NextResponse } from "next/server";
import { corsPreflight, withCors } from "@/lib/api/cors";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

interface CityFallback {
  region: string;
  city: string;
  subCity: string;
  lat: number;
  lng: number;
}

const ETHIOPIAN_PLACES: CityFallback[] = [
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Bole", lat: 8.995, lng: 38.785 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Shiromeda", lat: 9.064, lng: 38.761 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Piazza", lat: 9.035, lng: 38.752 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Kazanchis", lat: 9.016, lng: 38.766 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Yeka", lat: 9.033, lng: 38.807 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Kirkos", lat: 9.005, lng: 38.755 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Lideta", lat: 9.011, lng: 38.736 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Nifas Silk-Lafto", lat: 8.963, lng: 38.737 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Kolfe Keranio", lat: 9.018, lng: 38.703 },
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Akaki Kality", lat: 8.895, lng: 38.789 },
  { region: "Oromia", city: "Adama", subCity: "Center", lat: 8.54, lng: 39.27 },
  { region: "Oromia", city: "Bishoftu", subCity: "Center", lat: 8.752, lng: 38.978 },
  { region: "Oromia", city: "Jimma", subCity: "Center", lat: 7.673, lng: 36.834 },
  { region: "Oromia", city: "Shashemene", subCity: "Center", lat: 7.2, lng: 38.6 },
  { region: "Amhara", city: "Gondar", subCity: "Piazza", lat: 12.6, lng: 37.4667 },
  { region: "Amhara", city: "Bahir Dar", subCity: "Lake Tana", lat: 11.5742, lng: 37.3614 },
  { region: "Amhara", city: "Dessie", subCity: "Center", lat: 11.13, lng: 39.633 },
  { region: "Sidama", city: "Hawassa", subCity: "Tabor", lat: 7.0504, lng: 38.4955 },
  { region: "South Ethiopia", city: "Arba Minch", subCity: "Sikela", lat: 6.033, lng: 37.55 },
  { region: "South Ethiopia", city: "Wolaita Sodo", subCity: "Center", lat: 6.86, lng: 37.76 },
  { region: "Tigray", city: "Mekelle", subCity: "Adi Haki", lat: 13.4967, lng: 39.4753 },
  { region: "Dire Dawa", city: "Dire Dawa", subCity: "Kezira", lat: 9.5931, lng: 41.8661 },
  { region: "Harari", city: "Harar", subCity: "Jugol", lat: 9.313, lng: 42.118 },
  { region: "Somali", city: "Jigjiga", subCity: "Center", lat: 9.35, lng: 42.8 },
];

function dedupeParts(parts: Array<string | null | undefined>): string[] {
  const seen = new Set<string>();
  const out: string[] = [];
  for (const raw of parts) {
    const clean = (raw ?? "").trim();
    if (!clean) continue;
    const key = clean.toLowerCase();
    if (!seen.has(key)) {
      seen.add(key);
      out.push(clean);
    }
  }
  return out;
}

async function reverseWithNominatim(lat: number, lng: number) {
  try {
    const url = new URL("https://nominatim.openstreetmap.org/reverse");
    url.searchParams.set("format", "jsonv2");
    url.searchParams.set("lat", String(lat));
    url.searchParams.set("lon", String(lng));
    url.searchParams.set("zoom", "16");
    url.searchParams.set("addressdetails", "1");
    url.searchParams.set("accept-language", "en");

    const res = await fetch(url.toString(), {
      headers: {
        "User-Agent": "ShiromedaMarketplace/1.0 (https://shiromeda-api.vercel.app)",
        Accept: "application/json",
      },
      signal: AbortSignal.timeout(4500),
      cache: "no-store",
    });
    if (!res.ok) return null;

    const json = (await res.json()) as {
      display_name?: string;
      address?: Record<string, string | undefined>;
    };
    const addr = json.address;
    if (!addr) return null;

    const rawCity =
      addr.city ||
      addr.town ||
      addr.village ||
      addr.municipality ||
      addr.county ||
      addr.state_district ||
      addr.state ||
      "";
    const rawSubCity =
      addr.neighbourhood ||
      addr.suburb ||
      addr.quarter ||
      addr.city_district ||
      addr.borough ||
      addr.hamlet ||
      addr.road ||
      "";
    const rawRegion = addr.state || addr.region || rawCity;
    const country = addr.country || "Ethiopia";

    const city = rawCity.trim() || rawRegion.trim();
    if (!city) return null;

    const subCity =
      rawSubCity.trim() && rawSubCity.trim().toLowerCase() !== city.toLowerCase()
        ? rawSubCity.trim()
        : null;
    const region = rawRegion.trim() || city;

    const shortParts = dedupeParts([city, subCity]);
    const fullParts = dedupeParts([city, subCity, region, country]);

    return {
      region,
      city,
      subCity,
      country,
      shortDisplay: shortParts.join(", "),
      displayLocation: fullParts.join(", "),
      exactAddress: json.display_name || fullParts.join(", "),
    };
  } catch {
    return null;
  }
}

export async function GET(req: NextRequest) {
  const latRaw = req.nextUrl.searchParams.get("lat");
  const lngRaw = req.nextUrl.searchParams.get("lng");
  const lat = latRaw !== null ? Number(latRaw) : NaN;
  const lng = lngRaw !== null ? Number(lngRaw) : NaN;

  if (!Number.isFinite(lat) || !Number.isFinite(lng) || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
    return withCors(
      req,
      NextResponse.json({ error: "Valid lat and lng query parameters are required." }, { status: 400 })
    );
  }

  const nominatim = await reverseWithNominatim(lat, lng);
  if (nominatim) {
    return withCors(req, NextResponse.json({ data: nominatim }));
  }

  let best = ETHIOPIAN_PLACES[0];
  let minDist = Number.POSITIVE_INFINITY;
  for (const c of ETHIOPIAN_PLACES) {
    const d = Math.hypot(c.lat - lat, c.lng - lng);
    if (d < minDist) {
      minDist = d;
      best = c;
    }
  }

  const shortParts = dedupeParts([best.city, best.subCity]);
  const fullParts = dedupeParts([best.city, best.subCity, best.region, "Ethiopia"]);

  return withCors(
    req,
    NextResponse.json({
      data: {
        region: best.region,
        city: best.city,
        subCity: best.subCity,
        country: "Ethiopia",
        shortDisplay: shortParts.join(", "),
        displayLocation: fullParts.join(", "),
      },
    })
  );
}
