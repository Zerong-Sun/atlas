import assert from "node:assert/strict";
import { test } from "node:test";
import { getReadyMethods } from "./index.ts";
import { METHOD_STORIES, getHexagramStory } from "./readingStories.ts";
import { METHOD_HOW_TO } from "./methodHowTo.ts";
import { getTarotCardStory } from "./tarotStories.ts";

test("each available method has a concrete scene and practical steps", () => {
  for (const method of getReadyMethods()) {
    assert.ok(METHOD_STORIES[method.id]?.length > 45, method.id);
    assert.doesNotMatch(METHOD_STORIES[method.id]!, /小故事：|不是.+而是|不能|不要/);
    assert.equal(METHOD_HOW_TO[method.id]?.length, 3, `${method.id} needs three actionable steps`);
  }
});

test("all 64 hexagrams and 78 tarot cards have their own teaching scene", () => {
  const hexStories = Array.from({ length: 64 }, (_, index) => getHexagramStory(index + 1, "卦"));
  assert.equal(new Set(hexStories).size, 64);
  assert.ok(hexStories.every(Boolean));
  const tarotIds = ["fool", "magician", "high-priestess", "empress", "emperor", "hierophant", "lovers", "chariot", "strength", "hermit", "wheel", "justice", "hanged-man", "death", "temperance", "devil", "tower", "star", "moon", "sun", "judgement", "world"];
  const ranks = ["ace", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "page", "knight", "queen", "king"];
  for (const suit of ["wands", "cups", "swords", "pentacles"]) for (const rank of ranks) tarotIds.push(`${suit}-${rank}`);
  assert.equal(tarotIds.length, 78);
  const cardStories = tarotIds.map(id => getTarotCardStory(id, "牌"));
  assert.equal(new Set(cardStories).size, 78);
  assert.ok(cardStories.every(story => !story.includes("有人停下来，仔细看看眼前发生的事")));
});
