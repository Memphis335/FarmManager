// Emails an invitation without using the manager's auth session.
//
// The Flutter client inserts the invitations row (RLS: manager or owner),
// then calls this function with that row's id and the user JWT.
// 1. GET /auth/v1/user proves the bearer token is a real user.
// 2. get_invitation_for_delivery, called with the same JWT, returns the row
//    only when auth.uid() is an active manager or owner of that business.
// 3. The service role key is used only after that check:
//    POST /auth/v1/invite for a new user (inviteUserByEmail), or
//    POST /auth/v1/otp with create_user false for an existing user
//    (the same call as signInWithOtp). generateLink is not used because it
//    does not send mail.
// Neither call includes a PKCE code challenge, so the link is not bound to
// the manager's device and the manager's session is not replaced.
//
// redirect_to is built here from APP_URL, or INVITE_BASE_URL when APP_URL is
// empty: {origin}/invite?token=...
//
// Required env (injected by Supabase, or set on the functions container):
//   SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY
//   APP_URL or INVITE_BASE_URL
//
// Deploy notes: backend/README.md, "Employee invites".

import {
  buildInviteRedirect,
  classifyAuthFailure,
  invitationDeliveryBlock,
  inviteBaseFromEnv,
  normalizeInviteEmail,
  readInvitation,
} from "./logic.ts";

const UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  try {
    return await handle(req);
  } catch (error) {
    const message = error instanceof Error ? error.message : "";
    if (
      message === "missing_invite_base_url" ||
      message === "invalid_invite_base_url"
    ) {
      return json(500, { ok: false, error: message });
    }
    console.error("send-invite failed");
    return json(500, { ok: false, error: "email_failed" });
  }
});

async function handle(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json(405, { ok: false, error: "method_not_allowed" });
  }

  const supabaseUrl = (Deno.env.get("SUPABASE_URL") ?? "").trim();
  const anonKey = (Deno.env.get("SUPABASE_ANON_KEY") ?? "").trim();
  const serviceRole = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
  if (!supabaseUrl || !anonKey || !serviceRole) {
    return json(500, { ok: false, error: "server_not_configured" });
  }

  const jwt = bearerToken(req);
  if (!jwt || jwt === serviceRole || jwt === anonKey) {
    return json(401, { ok: false, error: "unauthorized" });
  }

  const invitationId = await readInvitationId(req);
  if (!invitationId) {
    return json(400, { ok: false, error: "invalid_invitation_id" });
  }

  const userResponse = await fetch(new URL("/auth/v1/user", withSlash(supabaseUrl)), {
    headers: {
      apikey: anonKey,
      Authorization: `Bearer ${jwt}`,
      Accept: "application/json",
    },
  });
  if (!userResponse.ok) {
    return json(401, { ok: false, error: "unauthorized" });
  }
  const userBody = await userResponse.json().catch(() => null);
  const userId = userBody && typeof userBody === "object"
    ? (userBody as { id?: unknown }).id
    : null;
  if (typeof userId !== "string" || !UUID.test(userId)) {
    return json(401, { ok: false, error: "unauthorized" });
  }

  const deliveryResponse = await fetch(
    new URL("/rest/v1/rpc/get_invitation_for_delivery", withSlash(supabaseUrl)),
    {
      method: "POST",
      headers: {
        apikey: anonKey,
        Authorization: `Bearer ${jwt}`,
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      body: JSON.stringify({ p_invitation_id: invitationId }),
    },
  );
  const deliveryPayload = await deliveryResponse.json().catch(() => null);
  if (!deliveryResponse.ok) {
    return rpcFailure(deliveryResponse.status, deliveryPayload);
  }
  const rowValue = Array.isArray(deliveryPayload) ? deliveryPayload[0] : null;
  const row = readInvitation(rowValue);
  if (!row) {
    return json(403, { ok: false, error: "not_authorized" });
  }

  const block = invitationDeliveryBlock(row, Date.now());
  if (block === "invalid_email") {
    return json(400, { ok: false, error: block });
  }
  if (block) {
    return json(409, { ok: false, error: block });
  }

  const redirectTo = buildInviteRedirect(
    inviteBaseFromEnv({
      APP_URL: Deno.env.get("APP_URL") ?? "",
      INVITE_BASE_URL: Deno.env.get("INVITE_BASE_URL") ?? "",
    }),
    row.token,
  );
  const email = normalizeInviteEmail(row.contact_info);

  const invited = await postAuth(supabaseUrl, serviceRole, "/auth/v1/invite", redirectTo, {
    email,
    data: {
      business_id: row.business_id,
      invited_role: row.role,
    },
  });
  if (invited.ok) {
    return json(200, { ok: true, delivery: "invite" });
  }

  const invitedFailure = classifyAuthFailure(invited.status, invited.body);
  if (invitedFailure === "exists") {
    const magic = await postAuth(supabaseUrl, serviceRole, "/auth/v1/otp", redirectTo, {
      email,
      create_user: false,
    });
    if (magic.ok) {
      return json(200, { ok: true, delivery: "magiclink" });
    }
    return authFailureResponse(classifyAuthFailure(magic.status, magic.body));
  }
  return authFailureResponse(invitedFailure);
}

function rpcFailure(status: number, payload: unknown): Response {
  const record = payload && typeof payload === "object"
    ? payload as { message?: unknown; code?: unknown }
    : {};
  const message = typeof record.message === "string" ? record.message : "";
  const code = typeof record.code === "string" ? record.code : "";
  if (status === 401 || message === "not_authenticated" || code === "28000") {
    return json(401, { ok: false, error: "unauthorized" });
  }
  if (message === "not_authorized" || code === "42501" || status === 403) {
    return json(403, { ok: false, error: "not_authorized" });
  }
  console.error(`send-invite delivery rpc status ${status}`);
  return json(502, { ok: false, error: "email_failed" });
}

function authFailureResponse(failure: ReturnType<typeof classifyAuthFailure>): Response {
  if (failure === "redirect_not_allowed") {
    return json(400, { ok: false, error: "redirect_not_allowed" });
  }
  if (failure === "rate_limited") {
    return json(429, { ok: false, error: "rate_limited" });
  }
  return json(502, { ok: false, error: "email_failed" });
}

async function postAuth(
  supabaseUrl: string,
  serviceRole: string,
  path: string,
  redirectTo: string,
  body: unknown,
): Promise<{ ok: boolean; status: number; body: string }> {
  const url = new URL(path, withSlash(supabaseUrl));
  url.searchParams.set("redirect_to", redirectTo);
  const response = await fetch(url, {
    method: "POST",
    headers: {
      apikey: serviceRole,
      Authorization: `Bearer ${serviceRole}`,
      "Content-Type": "application/json",
      Accept: "application/json",
    },
    body: JSON.stringify(body),
  });
  const text = await response.text();
  return { ok: response.ok, status: response.status, body: text.slice(0, 500) };
}

function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(\S+)$/i.exec(header);
  if (!match) return null;
  const token = match[1];
  if (token.split(".").length !== 3) return null;
  return token;
}

async function readInvitationId(req: Request): Promise<string | null> {
  let payload: unknown;
  try {
    payload = await req.json();
  } catch {
    return null;
  }
  if (!payload || typeof payload !== "object") return null;
  const id = (payload as { invitation_id?: unknown }).invitation_id;
  if (typeof id !== "string" || !UUID.test(id)) return null;
  return id;
}

function withSlash(base: string): string {
  return base.endsWith("/") ? base : `${base}/`;
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
