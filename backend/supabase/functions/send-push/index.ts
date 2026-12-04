// Sends an FCM HTTP v1 message for a notifications INSERT.
// Secrets (supabase secrets set, never commit them):
//   FCM_SERVICE_ACCOUNT  — Firebase service account JSON
//   PUSH_WEBHOOK_SECRET  — shared header checked against x-webhook-secret
//
// Without those secrets the function skips and returns 200 so an unconfigured
// project does not retry forever. Inbox rows are already stored by notify_user.

type ServiceAccount = {
  client_email: string;
  private_key: string;
  project_id: string;
  token_uri?: string;
};

type NotificationRecord = {
  id?: string;
  user_id?: string;
  task_id?: string | null;
  title?: string;
  body?: string | null;
  type?: string;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

let cachedToken: { value: string; exp: number } | null = null;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return json(200, { ok: true });
  }
  if (req.method !== "POST") {
    return json(405, { error: "method_not_allowed" });
  }

  const accountJson = Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "";
  const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "";
  if (accountJson.trim() === "" || webhookSecret.trim() === "") {
    return json(200, {
      skipped: true,
      reason: "FCM_SERVICE_ACCOUNT or PUSH_WEBHOOK_SECRET is not set",
    });
  }

  const provided = req.headers.get("x-webhook-secret") ?? "";
  if (!secretsMatch(provided, webhookSecret)) {
    return json(401, { error: "unauthorized" });
  }

  let account: ServiceAccount;
  try {
    account = JSON.parse(accountJson) as ServiceAccount;
  } catch {
    return json(500, { error: "FCM_SERVICE_ACCOUNT is not valid JSON" });
  }
  if (!account.client_email || !account.private_key || !account.project_id) {
    return json(500, { error: "FCM_SERVICE_ACCOUNT is missing required fields" });
  }

  let payload: unknown;
  try {
    payload = await req.json();
  } catch {
    return json(400, { error: "invalid_json" });
  }

  const record = readRecord(payload);
  if (!record?.user_id || !UUID.test(record.user_id)) {
    return json(400, { error: "notification record missing user_id" });
  }
  if (!notificationAllowed(record.type ?? "team_update", await loadPreferences(record.user_id))) {
    return json(200, { skipped: true, reason: "preference_disabled" });
  }

  const tokens = await loadTokens(record.user_id);
  if (tokens.length === 0) {
    return json(200, { skipped: true, reason: "no_device_tokens", sent: 0 });
  }

  let accessToken: string;
  try {
    accessToken = await googleAccessToken(account);
  } catch (error) {
    return json(502, { error: "fcm_auth_failed", detail: errorText(error) });
  }

  const results = [];
  for (const token of tokens) {
    results.push(await sendOne(account.project_id, accessToken, token, record));
  }
  return json(200, {
    sent: results.filter((item) => item.ok).length,
    results,
  });
});

function readRecord(payload: unknown): NotificationRecord | null {
  if (!payload || typeof payload !== "object") return null;
  const body = payload as Record<string, unknown>;
  const record = (body.record ?? body) as Record<string, unknown>;
  if (!record || typeof record !== "object") return null;
  return {
    id: stringOrNull(record.id) ?? undefined,
    user_id: stringOrNull(record.user_id) ?? undefined,
    task_id: stringOrNull(record.task_id),
    title: stringOrNull(record.title) ?? "Farm Manager",
    body: stringOrNull(record.body),
    type: stringOrNull(record.type) ?? "team_update",
  };
}

function stringOrNull(value: unknown): string | null {
  return typeof value === "string" && value.length > 0 ? value : null;
}

type Preferences = {
  task_reminders: boolean;
  team_updates: boolean;
  daily_summary: boolean;
};

function notificationAllowed(type: string, prefs: Preferences): boolean {
  if (type === "task_due_soon" || type === "task_overdue") return prefs.task_reminders;
  if (type === "daily_summary") return prefs.daily_summary;
  return prefs.team_updates;
}

async function loadPreferences(userId: string): Promise<Preferences> {
  const fallback: Preferences = {
    task_reminders: true,
    team_updates: true,
    daily_summary: false,
  };
  const base = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!base || !key) return fallback;
  const url =
    `${base}/rest/v1/notification_preferences?user_id=eq.${userId}&select=task_reminders,team_updates,daily_summary`;
  const response = await fetch(url, { headers: serviceHeaders(key) });
  if (!response.ok) return fallback;
  const rows = await response.json();
  if (!Array.isArray(rows) || rows.length === 0) return fallback;
  const row = rows[0] as Record<string, unknown>;
  return {
    task_reminders: row.task_reminders !== false,
    team_updates: row.team_updates !== false,
    daily_summary: row.daily_summary === true,
  };
}

async function loadTokens(userId: string): Promise<string[]> {
  const base = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!base || !key) return [];
  const url = `${base}/rest/v1/device_tokens?user_id=eq.${userId}&select=token`;
  const response = await fetch(url, { headers: serviceHeaders(key) });
  if (!response.ok) return [];
  const rows = await response.json();
  if (!Array.isArray(rows)) return [];
  return rows
    .map((row) => (row && typeof row.token === "string" ? row.token : ""))
    .filter((token) => token.length > 0);
}

async function sendOne(
  projectId: string,
  accessToken: string,
  token: string,
  record: NotificationRecord,
): Promise<{ ok: boolean; token: string; status: number; error?: string }> {
  const data: Record<string, string> = {
    type: record.type ?? "team_update",
  };
  if (record.id) data.notification_id = record.id;
  if (record.task_id) data.task_id = record.task_id;

  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification: {
            title: record.title ?? "Farm Manager",
            body: record.body ?? "",
          },
          data,
          android: { priority: "HIGH" },
          apns: { payload: { aps: { sound: "default" } } },
        },
      }),
    },
  );

  if (response.ok) return { ok: true, token, status: response.status };

  const detail = await response.text();
  if (response.status === 404 || detail.includes("UNREGISTERED") || detail.includes("NOT_FOUND")) {
    await deleteToken(token);
  }
  return { ok: false, token, status: response.status, error: detail.slice(0, 500) };
}

async function deleteToken(token: string): Promise<void> {
  const base = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!base || !key) return;
  await fetch(
    `${base}/rest/v1/device_tokens?token=eq.${encodeURIComponent(token)}`,
    { method: "DELETE", headers: serviceHeaders(key) },
  );
}

function serviceHeaders(key: string): HeadersInit {
  return {
    apikey: key,
    Authorization: `Bearer ${key}`,
    Accept: "application/json",
  };
}

async function googleAccessToken(account: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.exp - 60 > now) return cachedToken.value;

  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claim = b64url(JSON.stringify({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: account.token_uri ?? "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const unsigned = `${header}.${claim}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(account.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)),
  );
  const assertion = `${unsigned}.${b64url(signature)}`;
  const response = await fetch(account.token_uri ?? "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!response.ok) {
    throw new Error(await response.text());
  }
  const body = await response.json() as { access_token?: string; expires_in?: number };
  if (!body.access_token) throw new Error("token response missing access_token");
  cachedToken = {
    value: body.access_token,
    exp: now + (body.expires_in ?? 3600),
  };
  return body.access_token;
}

function pemToDer(pem: string): ArrayBuffer {
  const body = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s+/g, "");
  const binary = atob(body);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

function b64url(input: string | Uint8Array): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

function secretsMatch(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function errorText(error: unknown): string {
  return error instanceof Error ? error.message.slice(0, 500) : "unknown";
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}
