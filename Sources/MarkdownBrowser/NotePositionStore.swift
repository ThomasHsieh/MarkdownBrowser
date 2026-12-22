import Foundation

/// 心得的閱讀位置與已讀紀錄（docs/SPEC.md 5.6）：心得路徑 → `{id, part, whole, read, t}`。
/// 不碰 UserDefaults，`AppSettings` 負責存回去；時間由呼叫端給，測試才決定得了誰新誰舊。
///
/// 上限 500 筆：心得一本書就二、三十份，UserDefaults 整份在啟動時讀進記憶體，只增不減會越來越肥。
struct NotePositionStore {
    private(set) var entries: [String: [String: Any]]
    let limit: Int

    /// 手動標成未讀、還開著的心得：重新打開之前不自動判斷。人多半就停在 50% 之後，
    /// 不擋的話下一次捲動又變回已讀，等於標不掉。只在這次執行期間有意義，不存。
    private var autoReadPaused: Set<String> = []

    init(entries: [String: [String: Any]], limit: Int = 500) {
        self.entries = entries
        self.limit = limit
    }

    /// 只有手動標記、沒打開過的心得沒有位置，要回 nil：回空的位置，網頁端會當成「有記住的位置」。
    func position(for path: String) -> [String: Any]? {
        guard let entry = entries[path] else { return nil }
        let position = entry.filter { $0.key != "t" && $0.key != "read" }   // 這兩個網頁端用不到
        return position.isEmpty ? nil : position
    }

    /// `read` 是網頁端這次的判斷。已讀不會自動取消：捲回開頭、檔案改寫都維持。
    mutating func set(_ position: [String: Any], for path: String, read: Bool = false, at time: Double) {
        let wasRead = isRead(path)   // 要在換掉舊紀錄之前問：還沒有 read 欄位的舊紀錄是從 whole 推的
        var entry = position
        entry["read"] = wasRead || (read && !autoReadPaused.contains(path))
        store(entry, for: path, at: time)
    }

    /// 心得在 App 開著時被改名：位置跟著搬。
    mutating func move(from old: String, to new: String) {
        guard old != new, let entry = entries[old] else { return }
        entries[new] = entry
        entries[old] = nil
    }

    // MARK: - 已讀

    func isRead(_ path: String) -> Bool { entries[path].map(Self.isRead) ?? false }

    var readPaths: Set<String> { Set(entries.filter { Self.isRead($0.value) }.keys) }

    /// 側欄右鍵選單的手動切換。
    mutating func mark(read: Bool, for path: String, at time: Double) {
        var entry = entries[path] ?? [:]
        entry["read"] = read
        store(entry, for: path, at: time)
        if read { autoReadPaused.remove(path) } else { autoReadPaused.insert(path) }
    }

    /// 打開一份心得：恢復自動判斷。
    mutating func opened(_ path: String) { autoReadPaused.remove(path) }

    /// 有已讀功能之前存的紀錄沒有 `read`，看最後停的地方有沒有超過一半。新的紀錄一律寫明
    /// true 或 false，跳轉過去的（超過一半但不算已讀）才不會被當成舊紀錄。
    /// 捲到底時 `whole` 是整數 1，經過 NSNumber 讀才不挑型別。
    private static func isRead(_ entry: [String: Any]) -> Bool {
        entry["read"] as? Bool ?? (((entry["whole"] as? NSNumber)?.doubleValue ?? 0) > 0.5)
    }

    private mutating func store(_ entry: [String: Any], for path: String, at time: Double) {
        entries[path] = entry
        entries[path]?["t"] = time
        guard entries.count > limit else { return }
        // 呼叫端給的是現在的時間，剛存的那筆一定最新、不會被丟
        let oldest = entries.sorted { ($0.value["t"] as? Double ?? 0) < ($1.value["t"] as? Double ?? 0) }
        for (key, _) in oldest.prefix(entries.count - limit) { entries[key] = nil }
    }
}
