import { expect, it, vi } from "vitest";
vi.mock("./battle/buildingRules", async (original) => {
  const actual = await original<typeof import("./battle/buildingRules")>();
  return { ...actual, BUILDING_CARDS: actual.BUILDING_CARDS.slice(0, 5) };
});
import { BUILDING_CARDS } from "./battle/buildingRules";
import { offerCards } from "./deckbuilding";
import { chooseStyle, newRun, previewStyle } from "./run";
it("候補不足では選べる全候補だけを提示し、所属未所持がないとき保証を免除する", () => {
  const r = chooseStyle(previewStyle(newRun(4, true), "護"), "護");
  expect(r.offered).toHaveLength(2);
  expect([...r.offered!].sort()).toEqual(["amplify", "heavy"]);
  expect(offerCards(r)).toBe(r);
});
it("未所持候補が0なら空の候補集合を保持し、乱数を余分に消費しない", () => {
  const r = chooseStyle(previewStyle(newRun(4, true), "護"), "護");
  const empty = {
    ...r,
    offered: undefined,
    champion: { ...r.champion!, deck: BUILDING_CARDS },
  };
  const offered = offerCards(empty);
  expect(offered.offered).toEqual([]);
  expect(offered.seed).toBe(empty.seed);
});
