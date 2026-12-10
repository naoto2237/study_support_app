import assert from "node:assert/strict";
import { test } from "node:test";
import { buildMessages, todayInJapan } from "../src/request.js";

const code = (c) => ({ code: c });

test("質問だけ", () => {
  assert.deepEqual(buildMessages({ question: " こんにちは " }), [
    { role: "user", content: [{ type: "text", text: "こんにちは" }] },
  ]);
});

test("続きの会話と画像", () => {
  const m = buildMessages({
    question: "これは？",
    image: { mediaType: "image/jpeg", data: "/9j/4AAQ" },
    history: [
      { role: "user", text: "a" },
      { role: "assistant", text: "b" },
    ],
  });
  assert.deepEqual(m.map((x) => x.role), ["user", "assistant", "user"]);
  assert.equal(m[2].content[0].image_url.url, "data:image/jpeg;base64,/9j/4AAQ");
});

test("おかしなものは断る", () => {
  const bad = (body, c) => assert.throws(() => buildMessages(body), code(c));
  bad(null, "bad_request");
  bad({ question: "" }, "bad_request");
  bad({ question: "あ".repeat(4001) }, "too_long");
  bad({ question: "a", history: [{ role: "system", text: "x" }, { role: "assistant", text: "y" }] }, "bad_request");
  bad({ question: "a", history: [{ role: "user", text: "x" }] }, "bad_request");
  bad({ question: "a", image: { mediaType: "image/heic", data: "AAAA" } }, "bad_image");
  bad({ question: "a", image: { mediaType: "image/png", data: "http://x" } }, "bad_image");
  bad({ question: "a", image: { mediaType: "image/png", data: "A".repeat(6_000_001) } }, "image_too_large");
});

test("日本の日付で変わる", () => {
  assert.equal(todayInJapan(Date.parse("2026-12-07T14:59:59Z")), "2026-12-07");
  assert.equal(todayInJapan(Date.parse("2026-12-07T15:00:00Z")), "2026-12-08");
});
