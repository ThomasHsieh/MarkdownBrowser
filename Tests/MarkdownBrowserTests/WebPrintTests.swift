import AppKit
import PDFKit
import Testing
import WebKit
@testable import MarkdownBrowser

/// 列印與存成 PDF（docs/SPEC.md 第 5 節）。WKWebView 在另一個 process 排版，
/// 同步的 `NSPrintOperation.run()` 等不到排版結果，會印出無止盡的空白頁 ——
/// 這組測試擋的就是那個退化。
@MainActor @Suite(.serialized) struct WebPrintTests {

    /// 等網頁載完的 navigation delegate
    private final class Loaded: NSObject, WKNavigationDelegate {
        var done: CheckedContinuation<Void, Never>?
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            done?.resume(); done = nil
        }
    }

    private func load(_ html: String) async -> (NSWindow, WKWebView, Loaded) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let web = WKWebView(frame: window.contentView!.bounds)
        window.contentView!.addSubview(web)
        let loaded = Loaded()
        web.navigationDelegate = loaded
        await withCheckedContinuation { c in
            loaded.done = c
            web.loadHTMLString(html, baseURL: nil)
        }
        return (window, web, loaded)
    }

    @Test func 存成PDF印得出內文而且頁數正常() async throws {
        let (window, web, loaded) = await load("""
            <!doctype html><html><meta charset="utf-8"><body>
            <h1>列印測試標題</h1><p>這一段要出現在 PDF 裡。</p>
            </body></html>
            """)
        _ = (window, loaded)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("WebPrintTests-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }

        let ok = await withCheckedContinuation { c in
            WebPrint.run(web, saveTo: url) { c.resume(returning: $0) }
        }

        #expect(ok)
        let pdf = try #require(PDFDocument(url: url))
        #expect(pdf.pageCount == 1)
        // PDF 抽字常把「一」抽成康熙部首「⼀」，NFKC 正規化後再比
        let text = pdf.string?.precomposedStringWithCompatibilityMapping ?? ""
        #expect(text.contains("這一段要出現在 PDF 裡"))
    }
}
