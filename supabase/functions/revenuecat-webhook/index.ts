// revenuecat-webhook — server-to-server entitlement sync.
//
// The only legitimate writer of users.is_premium / users.premium_until. The app
// reads its own state from the RevenueCat SDK cache; anything server-side reads
// the row, so the row has to track RC's authoritative state.
//
// 006_premium.sql installs a trigger that reverts premium writes from any role
// but service_role — this function connects with the service-role key and is
// therefore the one path through it.
//
// Configuration:
//   - The same secret value in both places:
//       Supabase Edge Function secret REVENUECAT_AUTH_HEADER
//       RevenueCat → Integrations → Webhooks → Authorization header value
//   - REVENUECAT_SECRET_KEY: a RevenueCat secret API key (v1), to read the subscriber.
//   - SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY are injected automatically.
//
// Mapping rule: the subscriber's current state is the source of truth, read with
// GET /v1/subscribers/{id}. Events arrive out of order (a late EXPIRATION after a
// RENEWAL would write false) and TRANSFER carries no app_user_id, so the event only
// says whom to refresh: app_user_id, or every id in transferred_from / transferred_to.
//   - entitlement with expires_date null → lifetime: is_premium = true, premium_until = null
//   - expires_date in the future         → is_premium = true, premium_until = expires_date
//   - otherwise                          → is_premium = false, premium_until = null
// Without the secret or when the API fails, the event's own expiration_at_ms decides.
// TEST events and ids that are not a user uuid ($RCAnonymousID — never one of our users,
// and the GET would create them) are skipped.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

// Must match IAPHelper.Entitlements.premium and the entitlement identifier in RevenueCat.
const ENTITLEMENT = "premium";

// app_user_id is the Supabase user id; anything else ($RCAnonymousID…, an alias) is not a users row,
// and a non-uuid in the uuid filter would fail the update and make RevenueCat retry forever.
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

interface RCEvent {
  type: string;
  app_user_id?: string;
  product_id?: string;
  expiration_at_ms?: number | null;
  entitlement_ids?: string[] | null;
  transferred_from?: string[];
  transferred_to?: string[];
}

interface RCWebhookBody {
  event?: RCEvent;
  api_version?: string;
}

interface PremiumState {
  isPremium: boolean;
  premiumUntil: string | null;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

// A one-time purchase of the entitlement has no expiration, which means lifetime, not free.
function fromEvent(event: RCEvent): PremiumState {
  if (event.type === "NON_RENEWING_PURCHASE" && event.expiration_at_ms == null &&
    event.entitlement_ids?.includes(ENTITLEMENT)) {
    return { isPremium: true, premiumUntil: null };
  }
  return fromExpiration(event.expiration_at_ms);
}

function fromExpiration(expirationMs: number | null | undefined): PremiumState {
  if (expirationMs == null || expirationMs <= Date.now()) {
    return { isPremium: false, premiumUntil: null };
  }
  return { isPremium: true, premiumUntil: new Date(expirationMs).toISOString() };
}

async function currentState(appUserId: string): Promise<PremiumState | null> {
  const secret = Deno.env.get("REVENUECAT_SECRET_KEY");
  if (!secret) return null;
  try {
    const response = await fetch(
      `https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(appUserId)}`,
      { headers: { authorization: `Bearer ${secret}` } },
    );
    if (!response.ok) {
      console.warn("subscriber_fetch_failed", { status: response.status });
      return null;
    }
    const body = await response.json();
    const entitlement = body?.subscriber?.entitlements?.[ENTITLEMENT];
    if (!entitlement) return { isPremium: false, premiumUntil: null };
    if (entitlement.expires_date === null) return { isPremium: true, premiumUntil: null };
    return fromExpiration(Date.parse(entitlement.expires_date));
  } catch (error) {
    console.warn("subscriber_fetch_failed", {
      error: error instanceof Error ? error.message : String(error),
    });
    return null;
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  // RC's standard webhook can only set the Authorization header, not a custom one.
  const expected = Deno.env.get("REVENUECAT_AUTH_HEADER");
  if (!expected) {
    return json({ error: "server_misconfigured" }, 500);
  }
  if (req.headers.get("authorization") !== expected) {
    return json({ error: "unauthorized" }, 401);
  }

  let body: RCWebhookBody;
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_json" }, 400);
  }

  const event = body.event;
  if (!event) {
    return json({ error: "missing_event" }, 400);
  }
  if (event.type === "TEST") {
    return json({ ok: true, skipped: "test" });
  }

  const ids = [
    ...new Set(
      event.type === "TRANSFER"
        ? [...(event.transferred_from ?? []), ...(event.transferred_to ?? [])]
        : [event.app_user_id ?? ""],
    ),
  ].filter((id) => UUID.test(id));
  // 200, not 400: RevenueCat retries a non-2xx, and there is no user of ours to write.
  if (ids.length === 0) {
    return json({ ok: true, skipped: "no_user" });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
    { auth: { persistSession: false } },
  );

  const written: { user_id: string; is_premium: boolean; premium_until: string | null; matched: number }[] = [];
  for (const id of ids) {
    // The payload's expiration only describes app_user_id; a transferred id without the API is left alone.
    const state = await currentState(id) ?? (id === event.app_user_id ? fromEvent(event) : null);
    if (!state) continue;

    const { error, count } = await supabase
      .from("users")
      .update({ is_premium: state.isPremium, premium_until: state.premiumUntil }, { count: "exact" })
      .eq("user_id", id);

    if (error) {
      console.error("update_failed", { user_id: id, error: error.message });
      return json({ error: "update_failed", message: error.message }, 500);
    }
    if (count === 0) {
      // RC can fire before the client has inserted its users row. Answering 2xx
      // stops the retry storm; the next event reconciles the state.
      console.warn("user_not_found", { user_id: id, event_type: event.type });
    }
    written.push({ user_id: id, is_premium: state.isPremium, premium_until: state.premiumUntil, matched: count ?? 0 });
  }

  return json({ ok: true, written });
});
