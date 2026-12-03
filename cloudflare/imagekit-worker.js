// ======================================================================
// Cloudflare Worker：プロフィール画像（ImageKit）のアップロードと削除
//
// アプリ（profile_edit_screen.dart・account_deleter.dart）から呼ぶ。
// ・ログインしている人だけが使える
//   （アプリは Authorization: Bearer <Firebase の IDトークン> を送る。ここで本物か確かめる）
// ・POST /        … アップロードしてよい合図（ImageKit の JWT）を返す
//                    ファイル名は「自分の uid_」で始まるものだけ、フォルダは profile_icons だけ
// ・POST /delete  … 自分の古いアイコン（profile_icons/自分のuid_….png）を消す
//
// Cloudflare の「設定 → 変数とシークレット」に入れるもの（コードには書かない）：
//   IMAGEKIT_PRIVATE_KEY … ImageKit の秘密鍵（private_…）※シークレット
//   IMAGEKIT_PUBLIC_KEY  … ImageKit の公開鍵（public_…）
//   FIREBASE_PROJECT_ID  … study-support-app-group
// ======================================================================

const FOLDER = "profile_icons";

export default {
  async fetch(request, env) {
    if (request.method !== "POST") {
      return json({ error: "POST だけ使えます" }, 405);
    }

    // ログインしている人か確かめる
    let uid;
    try {
      uid = await verifyFirebaseIdToken(request, env.FIREBASE_PROJECT_ID);
    } catch (e) {
      return json({ error: "ログインを確かめられませんでした" }, 401);
    }

    const path = new URL(request.url).pathname;
    let body = {};
    try {
      body = await request.json();
    } catch (_) {
      // 本文がなくてもよい
    }

    if (path === "/delete") {
      return deleteOldIcon(body.url, uid, env);
    }
    return issueUploadToken(body.uploadPayload, uid, env);
  },
};

// ----------------------------------------------------------------------
// アップロードしてよい合図（JWT）を作る
// ----------------------------------------------------------------------
async function issueUploadToken(payload, uid, env) {
  const fileName = String(payload?.fileName ?? "");

  // 自分の uid で始まる .png だけ（ほかの人の名前や、ほかのフォルダには上げられない）
  if (!new RegExp(`^${escapeRegExp(uid)}_\\d+\\.png$`).test(fileName)) {
    return json({ error: "ファイル名が正しくありません" }, 400);
  }

  const now = Math.floor(Date.now() / 1000);
  const token = await signHs256(
    { alg: "HS256", typ: "JWT", kid: env.IMAGEKIT_PUBLIC_KEY },
    {
      fileName,
      folder: FOLDER,
      useUniqueFileName: "false",
      iat: now,
      // 合図は10分だけ使える
      exp: now + 600,
    },
    env.IMAGEKIT_PRIVATE_KEY,
  );

  return json({ token, publicKey: env.IMAGEKIT_PUBLIC_KEY });
}

// ----------------------------------------------------------------------
// 自分の古いアイコンを消す
// ----------------------------------------------------------------------
async function deleteOldIcon(url, uid, env) {
  let name;
  try {
    const parts = new URL(String(url)).pathname.split("/");
    name = decodeURIComponent(parts[parts.length - 1]);
    if (parts[parts.length - 2] !== FOLDER) throw new Error();
  } catch (_) {
    return json({ error: "URL が正しくありません" }, 400);
  }

  // 自分のファイルだけ消せる
  if (!name.startsWith(`${uid}_`)) {
    return json({ error: "自分の画像ではありません" }, 403);
  }

  const auth = "Basic " + btoa(`${env.IMAGEKIT_PRIVATE_KEY}:`);

  // ファイル名から、ImageKit のファイルの番号（fileId）をさがす
  const query = encodeURIComponent(`name = "${name}"`);
  const listRes = await fetch(
    `https://api.imagekit.io/v1/files?path=/${FOLDER}/&searchQuery=${query}`,
    { headers: { Authorization: auth } },
  );
  if (!listRes.ok) return json({ error: "画像をさがせませんでした" }, 502);

  const files = await listRes.json();
  for (const file of files) {
    if (file.name !== name) continue;
    await fetch(`https://api.imagekit.io/v1/files/${file.fileId}`, {
      method: "DELETE",
      headers: { Authorization: auth },
    });
  }

  return json({ deleted: true });
}

// ----------------------------------------------------------------------
// Firebase の IDトークンを確かめて、uid を返す（だめなら throw）
// https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library
// ----------------------------------------------------------------------
async function verifyFirebaseIdToken(request, projectId) {
  const header = request.headers.get("Authorization") ?? "";
  const match = header.match(/^Bearer (.+)$/);
  if (!match) throw new Error("no token");

  const [h, p, s] = match[1].split(".");
  const head = JSON.parse(b64urlDecodeText(h));
  const body = JSON.parse(b64urlDecodeText(p));
  const now = Math.floor(Date.now() / 1000);

  if (head.alg !== "RS256") throw new Error("alg");
  if (body.aud !== projectId) throw new Error("aud");
  if (body.iss !== `https://securetoken.google.com/${projectId}`) throw new Error("iss");
  if (!(body.exp > now)) throw new Error("exp");
  if (!(body.iat <= now + 60)) throw new Error("iat");
  if (typeof body.sub !== "string" || body.sub.length === 0) throw new Error("sub");

  // Google の公開鍵で署名を確かめる
  const jwksRes = await fetch(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
    { cf: { cacheTtl: 3600, cacheEverything: true } },
  );
  const { keys } = await jwksRes.json();
  const jwk = keys.find((k) => k.kid === head.kid);
  if (!jwk) throw new Error("kid");

  const key = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const ok = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    key,
    b64urlDecodeBytes(s),
    new TextEncoder().encode(`${h}.${p}`),
  );
  if (!ok) throw new Error("signature");

  return body.sub;
}

// ----------------------------------------------------------------------
// こまかい道具
// ----------------------------------------------------------------------
async function signHs256(header, payload, secret) {
  const enc = (obj) => b64urlEncode(new TextEncoder().encode(JSON.stringify(obj)));
  const data = `${enc(header)}.${enc(payload)}`;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(data));
  return `${data}.${b64urlEncode(new Uint8Array(sig))}`;
}

function b64urlEncode(bytes) {
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function b64urlDecodeBytes(text) {
  const b64 = text.replace(/-/g, "+").replace(/_/g, "/");
  const bin = atob(b64 + "=".repeat((4 - (b64.length % 4)) % 4));
  return Uint8Array.from(bin, (c) => c.charCodeAt(0));
}

function b64urlDecodeText(text) {
  return new TextDecoder().decode(b64urlDecodeBytes(text));
}

function escapeRegExp(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}
