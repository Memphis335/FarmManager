// Decision helpers for the send-invite Edge Function.
// Kept free of Deno globals so they can be unit-tested with Node.

const INVITE_EMAIL =
  /^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$/;

export type InvitationRecord = {
  id: string;
  business_id: string;
  contact_info: string;
  role: string;
  token: string;
  status: string;
  expires_at: string;
};

export function isValidInviteEmail(value: string): boolean {
  const trimmed = value.trim();
  if (trimmed.length === 0 || trimmed.length > 320) return false;
  return INVITE_EMAIL.test(trimmed);
}

export function normalizeInviteEmail(value: string): string {
  return value.trim().toLowerCase();
}

/// APP_URL wins. INVITE_BASE_URL is only the fallback.
export function inviteBaseFromEnv(
  env: { APP_URL?: string; INVITE_BASE_URL?: string },
): string {
  const app = (env.APP_URL ?? "").trim();
  if (app) return app;
  return (env.INVITE_BASE_URL ?? "").trim();
}

/// Public app origin plus /invite?token=. Throws a stable error code.
export function buildInviteRedirect(base: string, token: string): string {
  const trimmed = base.trim().replace(/\/+$/, "");
  if (!trimmed) throw new Error("missing_invite_base_url");
  if (!token) throw new Error("missing_token");
  let url: URL;
  try {
    url = new URL(trimmed);
  } catch {
    throw new Error("invalid_invite_base_url");
  }
  if (url.protocol !== "http:" && url.protocol !== "https:") {
    throw new Error("invalid_invite_base_url");
  }
  if (url.username || url.password) {
    throw new Error("invalid_invite_base_url");
  }
  url.pathname = "/invite";
  url.search = "";
  url.hash = "";
  url.searchParams.set("token", token);
  return url.toString();
}

export function readInvitation(value: unknown): InvitationRecord | null {
  if (!value || typeof value !== "object") return null;
  const row = value as Record<string, unknown>;
  if (
    typeof row.id !== "string" ||
    typeof row.business_id !== "string" ||
    typeof row.contact_info !== "string" ||
    typeof row.role !== "string" ||
    typeof row.token !== "string" ||
    typeof row.status !== "string" ||
    typeof row.expires_at !== "string"
  ) {
    return null;
  }
  if (row.token.length === 0 || row.token.length > 256) return null;
  return {
    id: row.id,
    business_id: row.business_id,
    contact_info: row.contact_info,
    role: row.role,
    token: row.token,
    status: row.status,
    expires_at: row.expires_at,
  };
}

/// Null when the row can be emailed. Otherwise a stable error code.
export function invitationDeliveryBlock(
  row: Pick<InvitationRecord, "status" | "expires_at" | "contact_info">,
  nowMs: number,
): string | null {
  if (row.status !== "pending") return "invitation_not_pending";
  const expires = Date.parse(row.expires_at);
  if (!Number.isFinite(expires) || expires <= nowMs) return "invitation_expired";
  if (!isValidInviteEmail(row.contact_info)) return "invalid_email";
  return null;
}

export function isAlreadyRegistered(status: number, body: string): boolean {
  if (status !== 400 && status !== 422) return false;
  const lower = body.toLowerCase();
  return (
    lower.includes("email_exists") ||
    lower.includes("already been registered") ||
    lower.includes("already registered") ||
    lower.includes("user_already_exists")
  );
}

export function isRedirectRejected(status: number, body: string): boolean {
  if (isAlreadyRegistered(status, body)) return false;
  if (status !== 400 && status !== 422) return false;
  return body.toLowerCase().includes("redirect");
}

export type AuthFailure =
  | "exists"
  | "redirect_not_allowed"
  | "rate_limited"
  | "failed";

export function classifyAuthFailure(status: number, body: string): AuthFailure {
  if (status === 429) return "rate_limited";
  if (isAlreadyRegistered(status, body)) return "exists";
  if (isRedirectRejected(status, body)) return "redirect_not_allowed";
  return "failed";
}
