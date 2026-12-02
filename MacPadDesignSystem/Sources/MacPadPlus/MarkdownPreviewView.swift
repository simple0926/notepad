import SwiftUI
import WebKit
import MacPadCore

/// v0.6.0: 原生 WKWebView Markdown 实时预览（仅在分屏切到「MD 预览」时启用，平时默认关闭）
struct MarkdownPreviewView: NSViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    let markdown: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.isElementFullscreenEnabled = false
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        render(in: webView, coordinator: context.coordinator)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        render(in: webView, coordinator: context.coordinator)
    }

    private func render(in webView: WKWebView, coordinator: Coordinator) {
        let isDark = (colorScheme == .dark)
        let sig = "\(isDark)-\(markdown.hashValue)-\(markdown.count)"
        guard sig != coordinator.lastSignature else { return }
        coordinator.lastSignature = sig
        let html = MarkdownHTMLRenderer.renderDocument(markdown: markdown, isDark: isDark)
        webView.loadHTMLString(html, baseURL: nil)
    }

    final class Coordinator {
        var lastSignature: String = ""
    }
}
