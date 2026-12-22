import Foundation
import Testing
@testable import MarkdownBrowser

/// 心得閱讀位置與已讀的紀錄（docs/SPEC.md 5.6）：上限淘汰、改名搬 key、已讀不會自動取消。
/// 上限用 3 筆代替 500 筆，時間由測試給，誰新誰舊才不必等真實時間。
@Suite struct NotePositionStoreTests {

    private func pos(_ id: String) -> [String: Any] { ["id": id, "part": 0.5, "whole": 0.2] }

    @Test func 未滿上限時新增不丟舊的() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos("a"), for: "/書/第1章.md", at: 100)
        store.set(pos("b"), for: "/書/第2章.md", at: 200)

        #expect(store.position(for: "/書/第1章.md")?["id"] as? String == "a")
        #expect(store.position(for: "/書/第2章.md")?["id"] as? String == "b")
    }

    /// 存的順序跟時間不一致：淘汰看的是存檔時間，不是插入順序
    @Test func 超過上限時丟最舊的剛存的留著() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos("a"), for: "/書/第1章.md", at: 300)
        store.set(pos("b"), for: "/書/第2章.md", at: 100)
        store.set(pos("c"), for: "/書/第3章.md", at: 200)
        store.set(pos("d"), for: "/書/第4章.md", at: 400)

        #expect(store.entries.count == 3)
        #expect(store.position(for: "/書/第2章.md") == nil)
        #expect(store.position(for: "/書/第1章.md") != nil)
        #expect(store.position(for: "/書/第3章.md") != nil)
        #expect(store.position(for: "/書/第4章.md")?["id"] as? String == "d")
    }

    @Test func 已滿時更新同一份不會擠掉別人() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos("a"), for: "/書/第1章.md", at: 100)
        store.set(pos("b"), for: "/書/第2章.md", at: 200)
        store.set(pos("c"), for: "/書/第3章.md", at: 300)
        store.set(pos("a2"), for: "/書/第1章.md", at: 400)

        #expect(store.entries.count == 3)
        #expect(store.position(for: "/書/第1章.md")?["id"] as? String == "a2")
        #expect(store.position(for: "/書/第2章.md") != nil)
    }

    @Test func 改名時位置搬到新路徑() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos("a"), for: "/書/第1章.md", at: 100)
        store.move(from: "/書/第1章.md", to: "/書/第1章_改名.md")

        #expect(store.position(for: "/書/第1章.md") == nil)
        #expect(store.position(for: "/書/第1章_改名.md")?["id"] as? String == "a")
    }

    /// 舊檔沒讀過、新檔名讀過（改名成以前用過的名字）：新檔名的紀錄不能被清掉
    @Test func 舊路徑沒紀錄時改名不動任何紀錄() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos("b"), for: "/書/第2章.md", at: 100)
        store.move(from: "/書/草稿.md", to: "/書/第2章.md")

        #expect(store.entries.count == 1)
        #expect(store.position(for: "/書/第2章.md")?["id"] as? String == "b")
    }

    /// 存檔時間是淘汰用的，不送給網頁端
    @Test func 讀出來的位置不含存檔時間() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos("a"), for: "/書/第1章.md", at: 100)

        let keys = Set(store.position(for: "/書/第1章.md")?.keys ?? [:].keys)
        #expect(keys == ["id", "part", "whole"])
    }

    // MARK: - 已讀

    private func pos(whole: Double) -> [String: Any] { ["id": "a", "part": 0.5, "whole": whole] }

    @Test func 讀過之後捲回開頭仍算已讀() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos(whole: 0.6), for: "/書/第1章.md", read: true, at: 100)
        store.set(pos(whole: 0), for: "/書/第1章.md", read: false, at: 200)

        #expect(store.isRead("/書/第1章.md"))
        #expect(store.position(for: "/書/第1章.md")?["whole"] as? Double == 0)   // 位置照樣更新
        #expect(store.readPaths == ["/書/第1章.md"])
    }

    /// 跳到後半段：位置超過一半，但網頁端說不算。存下來再讀回來，不能被當成舊紀錄推成已讀
    @Test func 跳到後半段不算已讀() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos(whole: 0.8), for: "/書/第1章.md", read: false, at: 100)
        #expect(!store.isRead("/書/第1章.md"))

        let reopened = NotePositionStore(entries: store.entries, limit: 3)
        #expect(!reopened.isRead("/書/第1章.md"))
    }

    /// 有這個功能之前存的紀錄沒有 read：停在一半之後的直接算已讀，剛好一半不算
    @Test func 沿用舊紀錄() {
        var store = NotePositionStore(entries: [
            "/書/第1章.md": ["id": "a", "part": 0.5, "whole": 0.72, "t": 100.0],
            "/書/第2章.md": ["id": "a", "part": 0.5, "whole": 0.5, "t": 100.0],
            "/書/第3章.md": ["whole": 1, "t": 100.0],
        ])
        #expect(store.readPaths == ["/書/第1章.md", "/書/第3章.md"])

        // 更新後第一次打開、停在開頭：舊紀錄推出來的已讀要留著
        store.set(pos(whole: 0), for: "/書/第1章.md", read: false, at: 200)
        #expect(store.isRead("/書/第1章.md"))
    }

    @Test func 改名時已讀跟著搬() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos(whole: 0.9), for: "/書/第1章.md", read: true, at: 100)
        store.move(from: "/書/第1章.md", to: "/書/第1章_改名.md")

        #expect(store.readPaths == ["/書/第1章_改名.md"])
    }

    /// 停在 95% 標成未讀：這次開著的期間再捲也不變回已讀，重新打開才恢復自動判斷
    @Test func 標成未讀後重新打開才再自動判斷() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.set(pos(whole: 0.95), for: "/書/第1章.md", read: true, at: 100)
        store.mark(read: false, for: "/書/第1章.md", at: 200)
        store.set(pos(whole: 1), for: "/書/第1章.md", read: true, at: 300)
        #expect(!store.isRead("/書/第1章.md"))

        store.opened("/書/第1章.md")
        #expect(!store.isRead("/書/第1章.md"))   // 打開本身不算讀過
        store.set(pos(whole: 1), for: "/書/第1章.md", read: true, at: 400)
        #expect(store.isRead("/書/第1章.md"))
    }

    /// 沒打開過就手動標成已讀：沒有位置可以還原，不能回一個空的位置給網頁端
    @Test func 沒打開過也能標成已讀() {
        var store = NotePositionStore(entries: [:], limit: 3)
        store.mark(read: true, for: "/書/第1章.md", at: 100)

        #expect(store.isRead("/書/第1章.md"))
        #expect(store.position(for: "/書/第1章.md") == nil)
    }

    @Test func 手動標記也守上限() {
        var store = NotePositionStore(entries: [:], limit: 2)
        store.mark(read: true, for: "/書/第1章.md", at: 100)
        store.mark(read: true, for: "/書/第2章.md", at: 200)
        store.mark(read: true, for: "/書/第3章.md", at: 300)

        #expect(store.readPaths == ["/書/第2章.md", "/書/第3章.md"])
    }
}
