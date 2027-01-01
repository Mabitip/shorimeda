import { Pool, type PoolClient, type QueryResultRow } from "pg";

declare global {
  var __shiromedaPgPool: Pool | undefined;
}

export function isDatabaseConfigured(): boolean {
  return Boolean(process.env.DATABASE_URL?.trim());
}

export function getPool(): Pool {
  const connectionString = process.env.DATABASE_URL?.trim();
  if (!connectionString) {
    throw new Error("DATABASE_URL is not configured in environment.");
  }

  if (!global.__shiromedaPgPool) {
    global.__shiromedaPgPool = new Pool({
      connectionString,
      ssl: { rejectUnauthorized: false },
      max: 15,
      idleTimeoutMillis: 30_000,
      connectionTimeoutMillis: 10_000,
      keepAlive: true,
    });
  }

  return global.__shiromedaPgPool;
}

export async function dbQuery<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params?: unknown[]
): Promise<{ rows: T[]; rowCount: number }> {
  const pool = getPool();
  const startedAt = performance.now();
  const res = await pool.query<T>(text, params);
  const elapsedMs = performance.now() - startedAt;
  if (elapsedMs > 500) {
    console.warn(
      `[DB Slow Query] ${elapsedMs.toFixed(1)}ms | ${text.replace(/\s+/g, " ").slice(0, 120)}`
    );
  }
  const rows = Array.isArray(res) ? [] : (res.rows ?? []);
  const rowCount = Array.isArray(res) ? 0 : (res.rowCount ?? rows.length);
  return { rows: rows as T[], rowCount };
}

export async function withDbTransaction<T>(
  fn: (client: PoolClient) => Promise<T>
): Promise<T> {
  const pool = getPool();
  const client = await pool.connect();
  try {
    await client.query("BEGIN");
    const result = await fn(client);
    await client.query("COMMIT");
    return result;
  } catch (err) {
    await client.query("ROLLBACK");
    throw err;
  } finally {
    client.release();
  }
}
