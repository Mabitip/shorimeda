export interface BackendResult<T = unknown> {
  ok: boolean;
  status: number;
  data?: T;
  error?: string;
  endpointMissing?: boolean;
}

const DEFAULT_TIMEOUT_MS = 15000;

export function getBackendBaseUrl(): string {
  const url =
    process.env.SHIROMEDA_BACKEND_URL ||
    process.env.NEXT_PUBLIC_BACKEND_URL ||
    "https://shiromeda.et";
  return url.replace(/\/+$/, "");
}

/**
 * Forwards requests from Next.js Admin Route Handlers to the configured Next.js REST backend.
 * Never swallows real backend errors or returns fabricated records.
 */
export async function proxyBackendRequest<T = unknown>(
  path: string,
  options: {
    method?: string;
    token?: string;
    body?: unknown;
    isFormData?: boolean;
    formData?: FormData;
    searchParams?: URLSearchParams;
  } = {}
): Promise<BackendResult<T>> {
  const baseUrl = getBackendBaseUrl();
  const normalizedPath = path.startsWith("/") ? path : `/${path}`;
  const query = options.searchParams?.toString();
  const targetUrl = `${baseUrl}${normalizedPath}${query ? `?${query}` : ""}`;

  const reqHeaders = new Headers();
  reqHeaders.set("Accept", "application/json");
  if (options.token) {
    reqHeaders.set("Authorization", `Bearer ${options.token}`);
  }

  let fetchBody: BodyInit | undefined;
  if (options.isFormData && options.formData) {
    fetchBody = options.formData;
  } else if (options.body !== undefined) {
    reqHeaders.set("Content-Type", "application/json");
    fetchBody = JSON.stringify(options.body);
  }

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), DEFAULT_TIMEOUT_MS);

  try {
    const response = await fetch(targetUrl, {
      method: options.method ?? "GET",
      headers: reqHeaders,
      body: fetchBody,
      cache: "no-store",
      signal: controller.signal,
    });

    const contentType = response.headers.get("content-type") ?? "";
    const isJson = contentType.includes("application/json");
    const payload = isJson ? await response.json().catch(() => null) : await response.text().catch(() => null);

    if (!response.ok) {
      const errorMsg =
        (payload && typeof payload === "object" && "message" in payload && String(payload.message)) ||
        (payload && typeof payload === "object" && "error" in payload && String(payload.error)) ||
        `Backend responded with HTTP ${response.status} for ${normalizedPath}`;

      return {
        ok: false,
        status: response.status,
        error: errorMsg,
        endpointMissing: response.status === 404 || response.status === 501,
        data: (payload as T) ?? undefined,
      };
    }

    const extracted =
      payload && typeof payload === "object" && "data" in payload && payload.data !== undefined
        ? (payload.data as T)
        : (payload as T);

    return {
      ok: true,
      status: response.status,
      data: extracted,
    };
  } catch (err) {
    const message =
      err instanceof Error && err.name === "AbortError"
        ? `Request to backend (${normalizedPath}) timed out after ${DEFAULT_TIMEOUT_MS / 1000}s.`
        : `Unable to reach Shiromeda backend at ${baseUrl}${normalizedPath}. Check SHIROMEDA_BACKEND_URL and network connectivity.`;
    return {
      ok: false,
      status: 502,
      error: message,
    };
  } finally {
    clearTimeout(timeout);
  }
}
