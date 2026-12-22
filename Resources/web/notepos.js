/* notepos.js —— 心得閱讀位置與已讀裡不碰 DOM 的決策（docs/SPEC.md 5.6）。
 * 單獨一個檔，make test 才能用 node 直接測，不必模擬整個網頁。 */
'use strict';

(function () {
  /* 由書帶動換心得時，要不要留在開檔還原到的位置。 */
  function keepIfInChapter({ restored, scopeAsked, scopeFound, inside }) {
    if (!restored) return false;           // 沒讀過：照舊到章標題（一章一檔就是開頭）
    if (!scopeAsked) return true;          // 整份心得就是那一章
    // 書要的章名在心得裡找不到（翻譯版本不同，SPEC 13.6）：不能當成整份是那一章而留在舊位置
    return scopeFound && inside;
  }

  /* 畫面停在現在這裡，是自己捲過來的，還是跳過來的（點大綱、點標記、搜尋、書同步過來）。
   * 光有輸入不算，要真的捲動了才算：在頁尾再滾一下滾輪，頁面沒動，不能把跳過來的變成自己捲的。
   * 跳過去之後又自己捲，就是在那裡往下讀，算。 */
  function scrollOrigin() {
    let input = false, own = false;
    return {
      jumped() { input = false; own = false; },
      userInput() { input = true; },
      scrolled() { if (input) own = true; },
      get own() { return own; },
    };
  }

  /* 這一刻算不算已讀。已讀不會自動取消是 Swift 那邊（NotePositionStore）的事，這裡只看當下。
   * 一個畫面放得下的沒有東西可捲，打開就算；只在打開時看，開著的期間不看：
   * 編輯器先清空再寫入的那一瞬間，長文也會變成放得下。 */
  function countsAsRead({ opening, fits, own, whole }) {
    if (opening && fits) return true;
    return own && whole > 0.5;
  }

  const api = { keepIfInChapter, scrollOrigin, countsAsRead };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else window.MBNotePos = api;
})();
