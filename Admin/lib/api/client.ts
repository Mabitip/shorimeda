export class AdminApiError extends Error {
  status: number;
  endpointMissing?: boolean;

  constructor(message: string, status = 500, endpointMissing = false) {
    super(message);
    this.name = "AdminApiError";
    this.status = status;
    this.endpointMissing = endpointMissing;
  }
}

interface FetchOptions extends RequestInit {
  params?: Record<string, string | number | boolean | undefined | null>;
}

function buildUrl(path: string, params?: FetchOptions["params"]): string {
  const cleanPath = path.startsWith("/") ? path : `/${path}`;
  if (!params) return cleanPath;
  const search = new URLSearchParams();
  Object.entries(params).forEach(([k, v]) => {
    if (v !== undefined && v !== null && v !== "") {
      search.set(k, String(v));
    }
  });
  const qs = search.toString();
  return qs ? `${cleanPath}?${qs}` : cleanPath;
}

/** Browser client communicating strictly with the Next.js Admin BFF routes. */
export async function adminApiFetch<T>(
  path: string,
  options: FetchOptions = {}
): Promise<T> {
  const { params, headers, body, ...rest } = options;
  const url = buildUrl(path, params);

  const reqHeaders = new Headers(headers);
  reqHeaders.set("Accept", "application/json");
  reqHeaders.set("X-Shiromeda-CSRF", "1");

  const isFormData = typeof FormData !== "undefined" && body instanceof FormData;
  if (!isFormData && body !== undefined && !reqHeaders.has("Content-Type")) {
    reqHeaders.set("Content-Type", "application/json");
  }

  const res = await fetch(url, {
    ...rest,
    headers: reqHeaders,
    body,
    credentials: "include",
  });

  const payload = await res.json().catch(() => null);
  if (!res.ok) {
    if (res.status === 401 && typeof window !== "undefined" && !url.includes("/auth/")) {
      window.location.href = "/login?reason=expired";
    }
    const msg =
      (payload && (payload.error || payload.message)) ||
      `Request failed (${res.status})`;
    throw new AdminApiError(msg, res.status, Boolean(payload?.endpointMissing));
  }

  return (payload?.data !== undefined ? payload.data : payload) as T;
}
