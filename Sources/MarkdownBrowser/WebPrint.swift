import AppKit
import WebKit

/// 列印與存成 PDF（docs/SPEC.md 第 5 節），版面交給 `print.css`。
enum WebPrint {

    /// `saveTo` 有值就不開列印對話框，直接存成那個 PDF（測試用）。
    ///
    /// 一定要用 `runModal(for:…)`，不能用同步的 `run()`：WKWebView 在另一個 process 排版，
    /// `run()` 等不到排版結果，印出來是無止盡的空白頁（實測 15 秒吐出 51 萬頁、131 MB），
    /// 存成 PDF 就是全白。
    static func run(_ webView: WKWebView, saveTo url: URL? = nil,
                    completion: @escaping (Bool) -> Void = { _ in }) {
        guard let window = webView.window else { completion(false); return }

        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        // 18mm／16mm，跟原本寫在 print.css 的 @page 邊界一樣。邊界只能在這裡給：
        // 兩邊各寫一組時，開列印對話框會用這裡排版、照 @page 算頁數，尾巴印不出來（SPEC 5.8）。
        info.topMargin = 51
        info.bottomMargin = 51
        info.leftMargin = 45
        info.rightMargin = 45
        info.horizontalPagination = .fit
        info.isHorizontallyCentered = false
        info.isVerticallyCentered = false
        if let url {
            info.jobDisposition = .save
            info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = url
        }

        let op = webView.printOperation(with: info)
        op.showsPrintPanel = url == nil
        op.showsProgressPanel = url == nil
        op.view?.frame = webView.bounds

        let done = Done(completion)
        op.runModal(for: window, delegate: done,
                    didRun: #selector(Done.printOperationDidRun(_:success:contextInfo:)),
                    contextInfo: Unmanaged.passRetained(done).toOpaque())
    }

    /// `runModal` 的回呼只能是 Objective-C selector。delegate 不會被 NSPrintOperation 留住，
    /// 所以經 contextInfo 自己 retain 一次，回呼時放掉。
    private final class Done: NSObject {
        let completion: (Bool) -> Void
        init(_ completion: @escaping (Bool) -> Void) { self.completion = completion }

        @objc func printOperationDidRun(_ op: NSPrintOperation, success: Bool,
                                        contextInfo: UnsafeMutableRawPointer?) {
            if let contextInfo { Unmanaged<Done>.fromOpaque(contextInfo).release() }
            completion(success)
        }
    }
}
