import crypto from "node:crypto";
import { dbQuery } from "@/lib/db/pool";
import type { AdminUser } from "@/types/admin";

export async function recordAdminAuditLog(params: {
  admin: AdminUser;
  action: string;
  targetType: string;
  targetId: string;
  previousValue?: unknown;
  newValue?: unknown;
  reason?: string;
  ipAddress?: string;
}): Promise<void> {
  await dbQuery(
    `INSERT INTO audit_logs (
       id, admin_id, admin_name, admin_role, action,
       target_type, target_id, previous_value, new_value, reason, ip_address
     ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9::jsonb, $10, $11)`,
    [
      `aud-${crypto.randomUUID()}`,
      params.admin.id,
      params.admin.fullName,
      params.admin.role,
      params.action,
      params.targetType,
      params.targetId,
      params.previousValue !== undefined
        ? JSON.stringify(params.previousValue)
        : null,
      params.newValue !== undefined ? JSON.stringify(params.newValue) : null,
      params.reason ?? null,
      params.ipAddress ?? null,
    ]
  );
}
