// Google Play Developer API for QuestFit Pro (D-116, D-117): read a subscription, acknowledge it,
// cancel its renewal. Signs in as the service account in the PLAY_SERVICE_ACCOUNT secret.
import { encodeBase64Url } from "jsr:@std/encoding@1/base64url";

export const PRODUCT = "questfit_pro";
export const PACKAGE = Deno.env.get("PLAY_PACKAGE") ?? "dev.aryansrivastava.questfit";

/** The subscriptionsv2 fields we use. */
export type PlaySub = {
  subscriptionState?: string;
  acknowledgementState?: string;
  linkedPurchaseToken?: string;
  externalAccountIdentifiers?: { obfuscatedExternalAccountId?: string };
  lineItems?: {
    productId?: string;
    expiryTime?: string;
    autoRenewingPlan?: { autoRenewEnabled?: boolean };
    offerDetails?: { basePlanId?: string };
  }[];
};

/** Google says this token is unknown or long expired (HTTP 410 / 404). */
export class GoneError extends Error {}

export interface Play {
  get(token: string): Promise<PlaySub>;
  acknowledge(token: string): Promise<void>;
  cancel(token: string): Promise<void>;
}

/** What a subscription means for access right now. Pure: tested in pro_test.ts. */
export function readSub(sub: PlaySub, now = Date.now()) {
  const item = sub.lineItems?.find((l) => l.productId === PRODUCT);
  if (!item?.expiryTime) return null;
  const expiry = Date.parse(item.expiryTime);
  const state = sub.subscriptionState ?? "";
  // Canceled keeps access until the paid period ends; on hold, paused, pending and expired don't.
  const active = expiry > now &&
    ["SUBSCRIPTION_STATE_ACTIVE", "SUBSCRIPTION_STATE_IN_GRACE_PERIOD", "SUBSCRIPTION_STATE_CANCELED"].includes(state);
  return {
    active,
    expiresAt: new Date(active ? expiry : now).toISOString(),
    basePlan: item.offerDetails?.basePlanId ?? null,
    autoRenewing: active && item.autoRenewingPlan?.autoRenewEnabled === true,
    owner: sub.externalAccountIdentifiers?.obfuscatedExternalAccountId ?? null,
    linked: sub.linkedPurchaseToken ?? null,
    needsAck: active && sub.acknowledgementState === "ACKNOWLEDGEMENT_STATE_PENDING",
  };
}

let cached: { token: string; until: number } | null = null;

async function accessToken(): Promise<string> {
  if (cached && cached.until > Date.now() + 60_000) return cached.token;
  const raw = Deno.env.get("PLAY_SERVICE_ACCOUNT");
  if (!raw) throw new Error("PLAY_SERVICE_ACCOUNT is not set");
  const sa = JSON.parse(raw) as { client_email: string; private_key: string };
  const now = Math.floor(Date.now() / 1000);
  const enc = (o: unknown) => encodeBase64Url(new TextEncoder().encode(JSON.stringify(o)));
  const unsigned = `${enc({ alg: "RS256", typ: "JWT" })}.${enc({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })}`;
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${encodeBase64Url(sig)}`,
    }),
  });
  if (!res.ok) throw new Error(`play auth ${res.status}`);
  const body = await res.json() as { access_token: string; expires_in: number };
  cached = { token: body.access_token, until: Date.now() + body.expires_in * 1000 };
  return body.access_token;
}

const base = () => `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PACKAGE}/purchases`;

async function call(url: string, method = "GET"): Promise<Response> {
  const auth = await accessToken();
  // A network error's message can carry the URL, and the URL carries the purchase token: rethrow a constant.
  const res = await fetch(url, { method, headers: { Authorization: `Bearer ${auth}` } })
    .catch(() => {
      throw new Error("play network error");
    });
  if (res.status === 410 || res.status === 404) throw new GoneError(`play ${res.status}`);
  if (!res.ok) throw new Error(`play ${res.status}`); // never log the token or the body
  return res;
}

export const googlePlay: Play = {
  async get(token) {
    return await (await call(`${base()}/subscriptionsv2/tokens/${encodeURIComponent(token)}`)).json() as PlaySub;
  },
  async acknowledge(token) {
    await call(`${base()}/subscriptions/${PRODUCT}/tokens/${encodeURIComponent(token)}:acknowledge`, "POST");
  },
  async cancel(token) {
    await call(`${base()}/subscriptions/${PRODUCT}/tokens/${encodeURIComponent(token)}:cancel`, "POST");
  },
};
