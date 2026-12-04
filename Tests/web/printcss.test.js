/* 列印／匯出 PDF 的紙張邊界只由 Swift 的 NSPrintInfo 決定（WebPrint.swift）。
 * print.css 以前也寫了 @page { margin }，跟 NSPrintInfo 的邊界並存。開列印對話框時
 * WebKit 用 NSPrintInfo 的邊界排版，頁數卻照 @page 的版面算，兩邊對不上，全文的尾巴
 * 整段印不出來（實測 60 萬字的心得只印到 80%、93.5%）。拿掉 @page 之後，開對話框與
 * 直接存檔兩條路的頁數、邊界、內容都一致。這條測試擋的是有人把 @page 加回去。 */
'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

test('print.css 不自己寫 @page 邊界，交給 NSPrintInfo', () => {
  const css = fs.readFileSync(
    path.join(__dirname, '../../Resources/web/print.css'), 'utf8');
  assert.doesNotMatch(css, /@page\s*\{[^}]*margin\s*:/,
    'print.css 又寫了 @page 邊界：開列印對話框時頁數會用這組、排版用 NSPrintInfo 那組，尾巴會印不出來');
});
