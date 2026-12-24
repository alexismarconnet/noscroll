import SwiftUI
import WebKit

/// Affiche dans SwiftUI la WKWebView conservée par le WebViewStore.
struct WebView: UIViewRepresentable {
    let controller: WebController

    func makeUIView(context: Context) -> WKWebView {
        controller.loadHomeIfNeeded()
        return controller.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
