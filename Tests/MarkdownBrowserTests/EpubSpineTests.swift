import Foundation
import Testing
import ZIPFoundation
@testable import MarkdownBrowser

/// spine 的 linear="no" 怎麼排進閱讀順序（docs/SPEC.md 13.5）。EPUB 是現場用 ZIP 組出來的，內容全部是編的。
@Suite struct EpubSpineTests {

    let folder: URL

    init() throws {
        // 放家目錄底下，理由同 ChapterMapTests
        folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MarkdownBrowser-tests/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func cleanUp() { try? FileManager.default.removeItem(at: folder) }

    /// 組一本最小的 EPUB：spine 照給的順序，每項 (id, linear)
    private func epub(_ spine: [(String, Bool)]) throws -> URL {
        let url = folder.appendingPathComponent("book.epub")
        let archive = try Archive(url: url, accessMode: .create)
        func add(_ path: String, _ text: String) throws {
            let data = Data(text.utf8)
            try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count),
                                 compressionMethod: .none) { position, size in
                data.subdata(in: Int(position)..<Int(position) + size)
            }
        }
        try add("mimetype", "application/epub+zip")
        try add("META-INF/container.xml", """
            <?xml version="1.0"?>
            <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
            <rootfiles><rootfile full-path="OEBPS/package.opf" media-type="application/oebps-package+xml"/></rootfiles>
            </container>
            """)
        let manifest = spine.map {
            "<item id=\"\($0.0)\" href=\"\($0.0).xhtml\" media-type=\"application/xhtml+xml\"/>"
        }.joined(separator: "\n")
        let refs = spine.map { "<itemref idref=\"\($0.0)\" linear=\"\($0.1 ? "yes" : "no")\"/>" }
            .joined(separator: "\n")
        try add("OEBPS/package.opf", """
            <?xml version="1.0"?>
            <package xmlns="http://www.idpf.org/2007/opf" version="3.0">
            <metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>測試書</dc:title></metadata>
            <manifest>\(manifest)</manifest>
            <spine>\(refs)</spine>
            </package>
            """)
        for (id, _) in spine {
            try add("OEBPS/\(id).xhtml", "<html xmlns=\"http://www.w3.org/1999/xhtml\"><body><p>\(id)</p></body></html>")
        }
        return url
    }

    private func order(_ book: EpubBook) -> [String] {
        book.spine.map { (($0.path as NSString).lastPathComponent as NSString).deletingPathExtension }
    }

    @Test func 標成非線性的封面仍在第一頁() throws {
        defer { cleanUp() }
        let book = try EpubBook(url: try epub([("cover", false), ("title", true), ("ch1", true), ("ch2", true)]))
        #expect(order(book) == ["cover", "title", "ch1", "ch2"])
    }

    @Test func 正文中間的非線性項目排到最後() throws {
        defer { cleanUp() }
        let book = try EpubBook(url: try epub([
            ("cover", false), ("ch1", true), ("note1", false), ("ch2", true), ("note2", false), ("ch3", true),
        ]))
        #expect(order(book) == ["cover", "ch1", "ch2", "ch3", "note1", "note2"])
    }

    @Test func 沒有非線性項目時照原順序() throws {
        defer { cleanUp() }
        let book = try EpubBook(url: try epub([("cover", true), ("ch1", true), ("ch2", true)]))
        #expect(order(book) == ["cover", "ch1", "ch2"])
    }
}
