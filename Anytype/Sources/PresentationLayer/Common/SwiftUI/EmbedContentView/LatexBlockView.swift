import Foundation
import SwiftUI
import UIKit
import WebKit

struct LatexRenderRequest: Hashable {
    let formula: String
    let fontSize: CGFloat
    let foreground: String

    static let maxHeight: CGFloat = 640

    static func canRender(_ formula: String) -> Bool {
        formula.utf8.count <= 8192 && !formula.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct LatexBlockView<Placeholder: View>: View {
    let formula: String
    @ViewBuilder let placeholder: () -> Placeholder

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var fontSize: CGFloat = 17

    var body: some View {
        let request = LatexRenderRequest(formula: formula, fontSize: min(max(fontSize, 8), 80), foreground: foreground)
        LatexRenderedContent(request: request, placeholder: placeholder)
            .id(request)
    }

    private var foreground: String {
        let traits = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        let color = UIColor.Text.primary.resolvedColor(with: traits)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
            return colorScheme == .dark ? "#ffffff" : "#000000"
        }
        func channel(_ component: CGFloat) -> Int { Int((min(max(component, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", channel(red), channel(green), channel(blue))
    }
}

private struct LatexRenderedContent<Placeholder: View>: View {
    let request: LatexRenderRequest
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var visible = false
    @State private var generation = UUID()
    @State private var height: CGFloat?
    @State private var failed = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if height == nil { placeholder() }
            if visible && !failed {
                LatexWebView(request: request) { [generation] result in
                    guard visible, self.generation == generation else { return }
                    height = result
                    failed = result == nil
                }
                .id(generation)
                .frame(height: height ?? 1)
                .opacity(height == nil ? 0 : 1)
                .allowsHitTesting(height != nil)
                .accessibilityHidden(height == nil)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            generation = UUID()
            visible = true
        }
        .onDisappear {
            generation = UUID()
            visible = false
            height = nil
            failed = false
        }
    }
}

struct LatexWebView: UIViewRepresentable {
    let request: LatexRenderRequest
    let onResult: @MainActor (CGFloat?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(request: request, onResult: onResult)
    }

    func makeUIView(context: Context) -> WKWebView {
        Self.makeWebView(coordinator: context.coordinator)
    }

    @MainActor
    static func makeWebView(coordinator: Coordinator) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsLinkPreview = false
        coordinator.load(webView)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.cancel()
        uiView.stopLoading()
        uiView.navigationDelegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        private let request: LatexRenderRequest
        private let onResult: @MainActor (CGFloat?) -> Void
        private var pageURL: URL?
        private var allowedNavigation = false
        private var task: Task<Void, Never>?
        private var timeout: Task<Void, Never>?
        private var active = true
        private var finished = false

        init(request: LatexRenderRequest, onResult: @escaping @MainActor (CGFloat?) -> Void) {
            self.request = request
            self.onResult = onResult
        }

        func load(_ webView: WKWebView) {
            guard let resources = Bundle.main.url(forResource: "KaTeX", withExtension: "bundle"),
                  FileManager.default.fileExists(atPath: resources.appendingPathComponent("index.html").path) else {
                task = Task { [weak self] in self?.finish(nil) }
                return
            }
            let page = resources.appendingPathComponent("index.html").standardizedFileURL
            pageURL = page
            timeout = Task { [weak self, weak webView] in
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                webView?.stopLoading()
                self?.finish(nil)
            }
            webView.loadFileURL(page, allowingReadAccessTo: resources)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard active, !allowedNavigation, navigationAction.targetFrame?.isMainFrame == true,
                  navigationAction.request.url?.standardizedFileURL == pageURL else { return .cancel }
            allowedNavigation = true
            return .allow
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard active, !finished, webView.url?.standardizedFileURL == pageURL else { return }
            task = Task { [weak self, weak webView] in
                guard let self, let webView else { return }
                do {
                    let value = try await webView.callAsyncJavaScript(
                        "return await window.renderLatex(formula, fontSize, foreground)",
                        arguments: ["formula": self.request.formula, "fontSize": Double(self.request.fontSize), "foreground": self.request.foreground],
                        in: nil,
                        contentWorld: .page
                    )
                    guard !Task.isCancelled else { return }
                    guard let number = value as? NSNumber, number.doubleValue.isFinite,
                          number.doubleValue > 0, number.doubleValue <= Double(LatexRenderRequest.maxHeight) else {
                        self.finish(nil)
                        return
                    }
                    self.finish(CGFloat(number.doubleValue))
                } catch {
                    self.finish(nil)
                }
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            finish(nil)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
            finish(nil)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard active else { return }
            if finished { onResult(nil) } else { finish(nil) }
        }

        func cancel() {
            active = false
            timeout?.cancel()
            task?.cancel()
        }

        private func finish(_ height: CGFloat?) {
            guard active, !finished else { return }
            finished = true
            timeout?.cancel()
            onResult(height)
        }
    }
}
