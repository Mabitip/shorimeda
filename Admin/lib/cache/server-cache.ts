interface CacheEntry<T> {
  value: T;
  expiresAt: number;
}

declare global {
  var __shiromedaServerCache: Map<string, CacheEntry<unknown>> | undefined;
  var __shiromedaInFlightCache: Map<string, Promise<unknown>> | undefined;
}

const store =
  global.__shiromedaServerCache ??
  (global.__shiromedaServerCache = new Map<string, CacheEntry<unknown>>());

const inFlight =
  global.__shiromedaInFlightCache ??
  (global.__shiromedaInFlightCache = new Map<string, Promise<unknown>>());

/**
 * In-memory TTL cache with single-flight request deduplication for public,
 * non-financial data (categories, banners, active ads, public catalog feeds).
 * Never use for wallet balances, top-ups, orders, or private user secrets.
 */
export async function getOrLoadCached<T>(
  key: string,
  ttlMs: number,
  loader: () => Promise<T>
): Promise<{ value: T; hit: boolean }> {
  const now = Date.now();
  const cached = store.get(key);
  if (cached && cached.expiresAt > now) {
    return { value: cached.value as T, hit: true };
  }

  const pending = inFlight.get(key);
  if (pending) {
    const val = (await pending) as T;
    return { value: val, hit: true };
  }

  const promise = loader()
    .then((value) => {
      store.set(key, { value, expiresAt: Date.now() + ttlMs });
      return value;
    })
    .finally(() => {
      inFlight.delete(key);
    });

  inFlight.set(key, promise);
  const value = await promise;
  return { value, hit: false };
}

export function invalidateCachePrefix(prefix: string): void {
  for (const key of store.keys()) {
    if (key.startsWith(prefix)) {
      store.delete(key);
    }
  }
}

export function invalidateAllPublicMarketplaceCache(): void {
  invalidateCachePrefix("home:");
  invalidateCachePrefix("products:");
  invalidateCachePrefix("product:");
  invalidateCachePrefix("categories");
  invalidateCachePrefix("ads:");
}
