import { NextRequest, NextResponse } from "next/server";
import { corsPreflight, withCors } from "@/lib/api/cors";

export async function OPTIONS(req: NextRequest) {
  return corsPreflight(req);
}

const ETHIOPIAN_CITIES = [
  { region: "Addis Ababa", city: "Addis Ababa", subCity: "Bole", lat: 9.0054, lng: 38.7636 },
  { region: "Oromia", city: "Adama", subCity: "Center", lat: 8.54, lng: 39.27 },
  { region: "Amhara", city: "Gondar", subCity: "Piazza", lat: 12.6, lng: 37.4667 },
  { region: "Amhara", city: "Bahir Dar", subCity: "Lake Tana", lat: 11.5742, lng: 37.3614 },
  { region: "Sidama", city: "Hawassa", subCity: "Tabor", lat: 7.0504, lng: 38.4955 },
  { region: "Tigray", city: "Mekelle", subCity: "Adi Haki", lat: 13.4967, lng: 39.4753 },
  { region: "Dire Dawa", city: "Dire Dawa", subCity: "Kezira", lat: 9.5931, lng: 41.8661 },
];

export async function GET(req: NextRequest) {
  const lat = Number(req.nextUrl.searchParams.get("lat") || 9.0054);
  const lng = Number(req.nextUrl.searchParams.get("lng") || 38.7636);

  let best = ETHIOPIAN_CITIES[0];
  let minDist = Number.POSITIVE_INFINITY;
  for (const c of ETHIOPIAN_CITIES) {
    const d = Math.hypot(c.lat - lat, c.lng - lng);
    if (d < minDist) {
      minDist = d;
      best = c;
    }
  }

  return withCors(
    req,
    NextResponse.json({
      data: {
        region: best.region,
        city: best.city,
        subCity: best.subCity,
        displayLocation: `${best.city}, ${best.subCity}, Ethiopia`,
      },
    })
  );
}
