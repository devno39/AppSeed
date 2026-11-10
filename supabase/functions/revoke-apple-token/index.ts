// revoke-apple-token — account deletion for a Sign in with Apple account.
//
// App Store Review Guideline 5.1.1(v): deleting an account that signed in with Apple
// must also revoke the app's Apple token. Apple only revokes a refresh token, and the
// app never holds one — so right before deletion the client asks Apple for a fresh
// authorizationCode (valid ~5 minutes, single use) and sends it here. This function:
//   1. verifies the caller's Supabase JWT (deployed WITH JWT verification),
//   2. runs delete_my_account() as the caller,
//   3. exchanges the code for a refresh token (POST /auth/token) using an ES256
//      client_secret signed with the Sign in with Apple key,
//   4. revokes it (POST /auth/revoke).
// Delete first: revoking before a delete that then fails leaves a live account whose Apple
// credential is gone, and the app's next activation signs it out. A failed revoke after the
// delete is only logged — Apple's side cannot be retried without a new code.
//
// Secrets (supabase secrets set …):
//   APPLE_TEAM_ID     — Apple Developer Team ID
//   APPLE_CLIENT_ID   — the app's bundle id (the client_id native Sign in with Apple uses)
//   APPLE_SIWA_KEY_ID — Key ID of a .p8 key with Sign in with Apple enabled
//   APPLE_SIWA_P8     — that .p8 private key, base64-encoded
// SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are injected automatically.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const APPLE_AUTH = "https://appleid.apple.com";
const CLIENT_SECRET_LIFETIME_SECONDS = 5 * 60;

function mustEnv(key: string): string {
    const value = Deno.env.get(key);
    if (!value) throw new Error(`missing env var: ${key}`);
    return value;
}

const SUPABASE_URL = mustEnv("SUPABASE_URL");
const SUPABASE_ANON_KEY = mustEnv("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = mustEnv("SUPABASE_SERVICE_ROLE_KEY");

const admin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false },
});

function json(body: unknown, status = 200): Response {
    return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

Deno.serve(async (req) => {
    if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

    const authorization = req.headers.get("authorization") ?? "";
    const jwt = authorization.replace(/^Bearer\s+/i, "");
    const { data: userData, error: userError } = await admin.auth.getUser(jwt);
    if (userError || !userData?.user) return json({ error: "unauthorized" }, 401);

    const body = await req.json().catch(() => null) as { authorization_code?: unknown } | null;
    const code = typeof body?.authorization_code === "string" ? body.authorization_code : null;

    // As the caller, so delete_my_account's auth.uid() is this user and no one else.
    const asUser = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
        auth: { persistSession: false },
        global: { headers: { authorization: `Bearer ${jwt}` } },
    });
    const { error: deleteError } = await asUser.rpc("delete_my_account");
    if (deleteError) {
        console.error("delete_failed", { error: deleteError.message });
        return json({ error: "delete_failed" }, 500);
    }

    let revoked = false;
    if (code) {
        try {
            revoked = await revokeAppleToken(code);
        } catch (error) {
            console.error("apple_revoke_failed", { error: error instanceof Error ? error.message : String(error) });
        }
    }

    return json({ ok: true, revoked });
});

async function revokeAppleToken(code: string): Promise<boolean> {
    const clientId = mustEnv("APPLE_CLIENT_ID");
    const clientSecret = await mintClientSecret(clientId);

    const tokenResponse = await fetch(`${APPLE_AUTH}/auth/token`, {
        method: "POST",
        headers: { "content-type": "application/x-www-form-urlencoded" },
        body: new URLSearchParams({
            client_id: clientId,
            client_secret: clientSecret,
            code,
            grant_type: "authorization_code",
        }),
    });
    if (!tokenResponse.ok) {
        console.error("apple_token_exchange_failed", { status: tokenResponse.status, body: await tokenResponse.text() });
        return false;
    }
    const tokens = await tokenResponse.json() as { refresh_token?: string; access_token?: string };
    const token = tokens.refresh_token ?? tokens.access_token;
    if (!token) return false;

    const revokeResponse = await fetch(`${APPLE_AUTH}/auth/revoke`, {
        method: "POST",
        headers: { "content-type": "application/x-www-form-urlencoded" },
        body: new URLSearchParams({
            client_id: clientId,
            client_secret: clientSecret,
            token,
            token_type_hint: tokens.refresh_token ? "refresh_token" : "access_token",
        }),
    });
    if (!revokeResponse.ok) {
        console.error("apple_revoke_rejected", { status: revokeResponse.status, body: await revokeResponse.text() });
        return false;
    }
    return true;
}

// client_secret is a JWT Apple verifies with the Sign in with Apple key: iss = team, sub = client id.
async function mintClientSecret(clientId: string): Promise<string> {
    const keyId = mustEnv("APPLE_SIWA_KEY_ID");
    const teamId = mustEnv("APPLE_TEAM_ID");
    const key = await importP8(mustEnv("APPLE_SIWA_P8"));

    const iat = Math.floor(Date.now() / 1000);
    const header = { alg: "ES256", kid: keyId };
    const payload = { iss: teamId, iat, exp: iat + CLIENT_SECRET_LIFETIME_SECONDS, aud: APPLE_AUTH, sub: clientId };
    const encoder = new TextEncoder();
    const signingInput = `${b64url(encoder.encode(JSON.stringify(header)))}.${b64url(encoder.encode(JSON.stringify(payload)))}`;
    const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, encoder.encode(signingInput));
    return `${signingInput}.${b64url(new Uint8Array(signature))}`;
}

async function importP8(base64Pem: string): Promise<CryptoKey> {
    const pem = atob(base64Pem);
    const base64 = pem.replace(/-----BEGIN PRIVATE KEY-----/, "").replace(/-----END PRIVATE KEY-----/, "").replace(/\s+/g, "");
    const binary = atob(base64);
    const pkcs8 = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) pkcs8[i] = binary.charCodeAt(i);
    return await crypto.subtle.importKey("pkcs8", pkcs8, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
}

function b64url(bytes: Uint8Array): string {
    let binary = "";
    for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
    return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
