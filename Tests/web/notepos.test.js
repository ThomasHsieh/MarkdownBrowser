/* 由書帶動換心得時，要不要留在還原到的位置（docs/SPEC.md 5.6）：
 * 記住的位置在這一章裡就留著，不在就到這一章的標題。
 * 「在不在章內」要量 DOM，由 app.js 算好傳進來；這裡只驗決策。 */
'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { keepIfInChapter, scrollOrigin, countsAsRead } = require('../../Resources/web/notepos.js');

test('書要求跳到章標題、心得裡卻找不到那個標題：不留，交給退路', () => {
  // 翻譯版本不同時章名常對不上（SPEC 13.6）。不能當成「整份就是那一章」
  assert.equal(keepIfInChapter({ restored: true, scopeAsked: true, scopeFound: false, inside: false }), false);
});

test('整份心得就是那一章（書沒要求章標題）：留在還原到的位置', () => {
  assert.equal(keepIfInChapter({ restored: true, scopeAsked: false, scopeFound: false, inside: false }), true);
});

test('這份心得沒有記住的位置：不留，交給到章標題的退路', () => {
  assert.equal(keepIfInChapter({ restored: false, scopeAsked: false, scopeFound: false, inside: false }), false);
});

test('單檔心得、還原到的位置就在書選的那一章裡：留著', () => {
  assert.equal(keepIfInChapter({ restored: true, scopeAsked: true, scopeFound: true, inside: true }), true);
});

test('單檔心得、還原到的位置在別章（上次停在第 3 章、書選了第 5 章）：不留，到第 5 章的標題', () => {
  assert.equal(keepIfInChapter({ restored: true, scopeAsked: true, scopeFound: true, inside: false }), false);
});

/* ── 已讀（docs/SPEC.md 5.6）：自己捲超過一半才算，跳過去的不算 ── */

/* 照順序餵事件，回傳停下來時算不算已讀 */
function readAfter(events, whole) {
  const origin = scrollOrigin();
  for (const e of events) origin[e]();
  return countsAsRead({ opening: false, fits: false, own: origin.own, whole });
}

test('自己捲過一半：已讀；剛好一半或不到：不算', () => {
  assert.equal(readAfter(['jumped', 'userInput', 'scrolled'], 0.51), true);
  assert.equal(readAfter(['jumped', 'userInput', 'scrolled'], 0.5), false);
  assert.equal(readAfter(['jumped', 'userInput', 'scrolled'], 0.2), false);
});

test('先自己捲一點、再點大綱跳到後半段：跳轉本身不算', () => {
  // 平滑捲動的跳轉會連續送出好幾個 scroll
  assert.equal(readAfter(['userInput', 'scrolled', 'jumped', 'scrolled', 'scrolled'], 0.8), false);
});

test('跳過去之後又自己往下捲：算', () => {
  assert.equal(readAfter(['jumped', 'scrolled', 'userInput', 'scrolled'], 0.8), true);
});

test('跳到最後面、滾了滾輪但頁面沒動：不算', () => {
  assert.equal(readAfter(['jumped', 'scrolled', 'userInput'], 1), false);
});

test('一個畫面放得下的心得：打開就算，開著的期間變短不算', () => {
  assert.equal(countsAsRead({ opening: true, fits: true, own: false, whole: 0 }), true);
  assert.equal(countsAsRead({ opening: false, fits: true, own: false, whole: 0 }), false);
});

test('打開長心得、回到上次的後半段位置：打開本身不算', () => {
  assert.equal(countsAsRead({ opening: true, fits: false, own: false, whole: 0.9 }), false);
});
