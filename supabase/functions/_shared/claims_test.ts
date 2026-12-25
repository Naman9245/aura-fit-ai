import assert from "node:assert/strict";
import { withSupabase } from "npm:@supabase/server@1.9.2";
import { accountOf } from "./claims.ts";

const user = "00000000-0000-4000-8000-00000000000a";

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
const encode = (value: unknown) =>
  base64url(new TextEncoder().encode(JSON.stringify(value)));

/** The same wrapper the functions run in, with a signing key of its own. */
async function project() {
  const pair = await crypto.subtle.generateKey(
    { name: "ECDSA", namedCurve: "P-256" },
    true,
    ["sign", "verify"],
  );
  const { kty, crv, x, y } = await crypto.subtle.exportKey(
    "jwk",
    pair.publicKey,
  );
  const now = Math.floor(Date.now() / 1000);

  const token = async (claims: Record<string, unknown>) => {
    const body = `${encode({ alg: "ES256", typ: "JWT", kid: "k1" })}.${
      encode({ iat: now, exp: now + 600, aud: "authenticated", ...claims })
    }`;
    const signature = await crypto.subtle.sign(
      { name: "ECDSA", hash: "SHA-256" },
      pair.privateKey,
      new TextEncoder().encode(body),
    );
    return `${body}.${base64url(new Uint8Array(signature))}`;
  };

  /** Every account the function would have spent an AI call on. */
  const served: string[] = [];
  const handler = withSupabase({
    auth: "user",
    cors: false,
    env: {
      url: "http://localhost:54321",
      publishableKeys: { default: "sb_publishable_test" },
      secretKeys: { default: "sb_secret_test" },
      jwks: {
        keys: [{ kty: kty!, crv, x, y, kid: "k1", alg: "ES256", use: "sig" }],
      },
    },
  }, (_req, ctx) => {
    const account = accountOf(ctx.jwtClaims);
    if (!account) {
      return Promise.resolve(new Response(null, { status: 401 }));
    }
    served.push(account);
    return Promise.resolve(new Response(null, { status: 200 }));
  });
  const ask = async (claims?: Record<string, unknown>) =>
    (await handler(
      new Request("http://localhost/parse-meal", {
        method: "POST",
        headers: claims
          ? { authorization: `Bearer ${await token(claims)}` }
          : {},
      }),
    )).status;
  return { ask, served };
}

Deno.test("only a real account gets past the wrapper to an AI call", async () => {
  const { ask, served } = await project();
  const account = { sub: user, role: "authenticated" };

  assert.equal(await ask({ ...account, is_anonymous: false }), 200);
  assert.deepEqual(served, [user]);

  assert.equal(await ask({ ...account, is_anonymous: true }), 401);
  assert.equal(await ask(), 401);
  assert.equal(await ask({ sub: user, role: "anon" }), 401);
  assert.deepEqual(served, [user]);
});

Deno.test("claims that are missing or odd", () => {
  const account = { sub: user, role: "authenticated" };
  // As in the database's rules, no flag means an account.
  assert.equal(accountOf(account), user);
  assert.equal(accountOf({ ...account, is_anonymous: "true" }), null);
  assert.equal(accountOf({ ...account, is_anonymous: 1 }), null);
  assert.equal(accountOf({ role: "authenticated" }), null);
  assert.equal(accountOf({ ...account, sub: "" }), null);
  assert.equal(accountOf({ sub: user }), null);
  assert.equal(accountOf(null), null);
  assert.equal(accountOf(undefined), null);
});
