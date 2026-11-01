// Dipwise's own accounts: email and password, stored in the DEVICES KV namespace. Passwords are salted and hashed with
// PBKDF2 and never stored or logged. Sessions are random tokens. Too many wrong passwords lock an email for 15 minutes.
const ITERATIONS = 100000;
const SESSION_DAYS = 365;

const bad = (status, error) => new Response(JSON.stringify({ error }), { status, headers: { "content-type": "application/json" } });
const ok = (body) => new Response(JSON.stringify(body), { headers: { "content-type": "application/json", "cache-control": "no-store" } });

function hex(bytes) {
  return [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function random(length) {
  return hex(crypto.getRandomValues(new Uint8Array(length)));
}

async function hash(password, salt) {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(password), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: new TextEncoder().encode(salt), iterations: ITERATIONS }, key, 256);
  return hex(bits);
}

function sameText(a, b) {
  if (a.length !== b.length) return false;
  let difference = 0;
  for (let i = 0; i < a.length; i++) difference |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return difference === 0;
}

async function startSession(env, account) {
  const token = random(32);
  await env.DEVICES.put(`session:${token}`, account.email, { expirationTtl: SESSION_DAYS * 86400 });
  return ok({ token, id: account.id, email: account.email, name: account.name ?? null });
}

async function readBody(request) {
  try {
    const body = await request.json();
    return { email: String(body.email ?? "").trim().toLowerCase(), password: String(body.password ?? ""), name: body.name ? String(body.name).trim().slice(0, 80) : null };
  } catch {
    return {};
  }
}

export async function signUp(request, env) {
  const { email, password, name } = await readBody(request);
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email ?? "")) return bad(400, "invalid_email");
  if ((password ?? "").length < 8) return bad(400, "weak_password");
  if (await env.DEVICES.get(`account:${email}`)) return bad(409, "email_taken");
  const salt = random(16);
  const account = { id: random(16), email, name, salt, hash: await hash(password, salt), created: Date.now() };
  await env.DEVICES.put(`account:${email}`, JSON.stringify(account));
  return startSession(env, account);
}

export async function logIn(request, env) {
  const { email, password } = await readBody(request);
  if (!email) return bad(400, "invalid_email");
  const attemptsKey = `attempts:${email}`;
  const attempts = Number((await env.DEVICES.get(attemptsKey)) ?? 0);
  if (attempts >= 10) return bad(429, "too_many_attempts");
  const stored = await env.DEVICES.get(`account:${email}`);
  const account = stored ? JSON.parse(stored) : null;
  // Hash even for an unknown email, so timing doesn't reveal who has an account.
  const candidate = await hash(password ?? "", account?.salt ?? "no-account");
  if (!account || !sameText(candidate, account.hash)) {
    await env.DEVICES.put(attemptsKey, String(attempts + 1), { expirationTtl: 900 });
    return bad(401, "wrong_credentials");
  }
  await env.DEVICES.delete(attemptsKey);
  return startSession(env, account);
}

export async function deleteAccount(request, env) {
  const token = (request.headers.get("authorization") ?? "").replace("Bearer ", "");
  const email = token ? await env.DEVICES.get(`session:${token}`) : null;
  if (!email) return bad(401, "not_signed_in");
  await env.DEVICES.delete(`account:${email}`);
  await env.DEVICES.delete(`session:${token}`);
  return ok({ deleted: true });
}
