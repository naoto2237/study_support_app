// ======================================================================
// アプリから届いた質問を確かめて、AI に送る形にする
//
// 届く形：{ question, image?: { mediaType, data }, history: [{ role, text }] }
// おかしなものは BadRequest を投げる（code は、アプリが見分けるための言葉）
// ======================================================================

export const MAX_TEXT = 4000; // 質問の文字数
const MAX_HISTORY_COUNT = 20;
const MAX_HISTORY_TEXT = 20000; // それまでのやりとりの、合計の文字数
const MAX_IMAGE_BASE64 = 6_000_000; // 画像（約4.5MB）
const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp", "image/gif"];

export class BadRequest extends Error {
  constructor(code) {
    super(code);
    this.code = code;
  }
}

export function buildMessages(body) {
  const question =
    typeof body?.question === "string" ? body.question.trim() : "";
  if (question === "") throw new BadRequest("bad_request");
  if (question.length > MAX_TEXT) throw new BadRequest("too_long");

  const messages = historyMessages(body.history ?? []);
  const content = [];

  if (body.image != null) {
    const { mediaType, data } = body.image;
    if (!IMAGE_TYPES.includes(mediaType)) throw new BadRequest("bad_image");
    if (typeof data !== "string" || !/^[A-Za-z0-9+/]+={0,2}$/.test(data)) {
      throw new BadRequest("bad_image");
    }
    if (data.length > MAX_IMAGE_BASE64) throw new BadRequest("image_too_large");
    content.push({
      type: "image_url",
      image_url: { url: `data:${mediaType};base64,${data}` },
    });
  }

  content.push({ type: "text", text: question });
  messages.push({ role: "user", content });
  return messages;
}

// それまでのやりとり。質問と答えが、交互に、そろっていること
function historyMessages(history) {
  if (!Array.isArray(history)) throw new BadRequest("bad_request");
  if (history.length > MAX_HISTORY_COUNT || history.length % 2 !== 0) {
    throw new BadRequest("bad_request");
  }

  let total = 0;
  return history.map((item, i) => {
    const role = i % 2 === 0 ? "user" : "assistant";
    const text = typeof item?.text === "string" ? item.text.trim() : "";
    if (item?.role !== role || text === "") throw new BadRequest("bad_request");
    total += text.length;
    if (total > MAX_HISTORY_TEXT) throw new BadRequest("too_long");
    return { role, content: text };
  });
}

// 日本の今日（例：2026-12-07）
export function todayInJapan(now = Date.now()) {
  return new Date(now + 9 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

export function todayInUtc(now = Date.now()) {
  return new Date(now).toISOString().slice(0, 10);
}
