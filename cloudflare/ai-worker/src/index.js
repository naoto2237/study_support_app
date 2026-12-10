// ======================================================================
// Cloudflare Worker：AIの中継（アプリ → ここ → Gemma 4）
//
// アプリ（lib/services/ai_tutor.dart）から呼ぶ。POST / だけ。
// ・AIは Cloudflare の中で動く Gemma 4（Workers AI）。無料枠で使い、キーはいらない
// ・ログインしている人だけが使える（Firebase の IDトークンを確かめる）
// ・1日に使える回数を、1人ずつと、全員の合計で数える（使われすぎを防ぐ）
// ・質問や答えの中身は、ここには保存しない。ログにも出さない
//
// 返す形：うまくいったら { text }、だめなら { error: "見分ける言葉" }
// ======================================================================

import { DurableObject } from "cloudflare:workers";
import { createRemoteJWKSet, jwtVerify } from "jose";
import { SYSTEM_PROMPT } from "./prompt.js";
import { BadRequest, buildMessages, todayInJapan, todayInUtc } from "./request.js";

const MODEL = "@cf/google/gemma-4-26b-a4b-it";
const MAX_BODY_BYTES = 7_000_000;

const ID_TOKEN_KEYS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);
const APP_CHECK_KEYS = createRemoteJWKSet(
  new URL("https://firebaseappcheck.googleapis.com/v1/jwks"),
);

export default {
  async fetch(request, env) {
    if (request.method !== "POST" || new URL(request.url).pathname !== "/") {
      return json({ error: "not_found" }, 404);
    }

    let uid;
    try {
      uid = await verifyUser(request, env);
      await verifyApp(request, env);
    } catch (_) {
      return json({ error: "unauthorized" }, 401);
    }

    let messages;
    try {
      messages = buildMessages(await readJson(request));
    } catch (e) {
      const code = e instanceof BadRequest ? e.code : "bad_request";
      return json({ error: code }, 400);
    }

    // 回数を先に1つ使う（同時に何回も押されても、上限をこえないように）
    // 1人の分は日本時間の0時、全員の分は Workers AI の無料枠と同じ朝9時（UTC の0時）に戻る
    const day = todayInJapan();
    const totalDay = todayInUtc();
    const mine = env.USAGE.get(env.USAGE.idFromName(`user:${uid}`));
    const total = env.USAGE.get(env.USAGE.idFromName("total"));

    if (!(await mine.take(day, Number(env.DAILY_LIMIT_PER_USER)))) {
      return json({ error: "user_limit" }, 429);
    }
    if (!(await total.take(totalDay, Number(env.DAILY_LIMIT_TOTAL)))) {
      await mine.giveBack(day);
      return json({ error: "total_limit" }, 429);
    }

    try {
      return await askModel(messages, env);
    } catch (e) {
      // 答えられなかったときは、使った回数を戻す
      await Promise.all([mine.giveBack(day), total.giveBack(totalDay)]);
      return errorResponse(e);
    }
  },
};

async function askModel(messages, env) {
  const result = await env.AI.run(
    MODEL,
    {
      messages: [{ role: "system", content: SYSTEM_PROMPT }, ...messages],
      max_completion_tokens: 1500,
      // 長く考えさせない（無料で使える量を節約し、早く答えるため）
      chat_template_kwargs: { enable_thinking: false },
    },
    { signal: AbortSignal.timeout(60_000) },
  );

  const choice = result.choices?.[0];
  const text = (choice?.message?.content ?? "").trim();

  // 途中で切れた答えは、まちがって伝わるので出さない
  if (text === "" || choice.finish_reason === "length") {
    return json({ error: "no_answer" }, 422);
  }
  return json({ text });
}

function errorResponse(e) {
  // 質問の中身が混ざらないよう、番号と種類だけをログに残す
  const code = String(e?.message ?? "").match(/\b(3\d{3}|5\d{3})\b/)?.[1];
  console.error("ai", e?.name, code);

  // 3036：無料で使える量を使いきった（日本時間の朝9時に戻る）
  if (code === "3036") return json({ error: "total_limit" }, 429);
  // 3040：混み合っている ／ 3007・時間切れ：答えが間に合わなかった
  if (code === "3040" || code === "3007" || e?.name === "TimeoutError") {
    return json({ error: "busy" }, 503);
  }
  return json({ error: "ai_unavailable" }, 502);
}

// ----------------------------------------------------------------------
// 使った回数を数える（1人に1つと、全員の合計に1つ）
// ----------------------------------------------------------------------
export class Usage extends DurableObject {
  async #count(day) {
    const saved = await this.ctx.storage.get("usage");
    return saved?.day === day ? saved.count : 0;
  }

  // まだ使えるなら、1つ使って true
  async take(day, limit) {
    const count = await this.#count(day);
    if (!(count < limit)) return false;
    await this.ctx.storage.put("usage", { day, count: count + 1 });
    return true;
  }

  async giveBack(day) {
    const count = await this.#count(day);
    if (count > 0) await this.ctx.storage.put("usage", { day, count: count - 1 });
  }
}

// ----------------------------------------------------------------------
// ログインしている人か（だめなら throw）
// ----------------------------------------------------------------------
async function verifyUser(request, env) {
  const token = request.headers.get("Authorization")?.match(/^Bearer (.+)$/)?.[1];
  const { payload } = await jwtVerify(token ?? "", ID_TOKEN_KEYS, {
    algorithms: ["RS256"],
    issuer: `https://securetoken.google.com/${env.FIREBASE_PROJECT_ID}`,
    audience: env.FIREBASE_PROJECT_ID,
    requiredClaims: ["exp", "iat", "sub"],
  });
  if (!payload.sub) throw new Error("sub");
  return payload.sub;
}

// 本物のこのアプリからか（REQUIRE_APP_CHECK が "true" のときだけ確かめる）
async function verifyApp(request, env) {
  if (env.REQUIRE_APP_CHECK !== "true") return;
  const token = request.headers.get("X-Firebase-AppCheck") ?? "";
  await jwtVerify(token, APP_CHECK_KEYS, {
    algorithms: ["RS256"],
    issuer: `https://firebaseappcheck.googleapis.com/${env.FIREBASE_PROJECT_NUMBER}`,
    audience: `projects/${env.FIREBASE_PROJECT_NUMBER}`,
    subject: env.FIREBASE_APP_ID,
    requiredClaims: ["exp"],
  });
}

async function readJson(request) {
  if (Number(request.headers.get("Content-Length") ?? 0) > MAX_BODY_BYTES) {
    throw new BadRequest("image_too_large");
  }
  return request.json();
}

function json(obj, status = 200) {
  return Response.json(obj, { status });
}
