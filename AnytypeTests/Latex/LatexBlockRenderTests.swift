import XCTest
import Services
import WebKit
@testable import Anytype

final class LatexBlockRenderTests: XCTestCase {
    func testBuilderPreservesFormulaWithoutTreatingItAsURL() {
        var block = BlockLatex()
        block.processor = .latex
        block.text = "https://example.invalid"
        let data = EmbedContentDataBuilder().build(from: block)
        XCTAssertEqual(data.latex, block.text)
        XCTAssertTrue(data.hasContent)
        XCTAssertNil(data.url)
    }

    func testOtherEmbedKeepsURL() {
        var block = BlockLatex()
        block.processor = .youtube
        block.text = "https://example.invalid/video"
        let data = EmbedContentDataBuilder().build(from: block)
        XCTAssertNil(data.latex)
        XCTAssertEqual(data.url?.absoluteString, block.text)
    }

    func testInputBounds() {
        XCTAssertFalse(LatexRenderRequest.canRender(""))
        XCTAssertFalse(LatexRenderRequest.canRender(" \n\t"))
        XCTAssertTrue(LatexRenderRequest.canRender(String(repeating: "x", count: 8192)))
        XCTAssertFalse(LatexRenderRequest.canRender(String(repeating: "x", count: 8193)))
        XCTAssertFalse(LatexRenderRequest.canRender(String(repeating: "я", count: 4097)))
    }

    @MainActor
    func testPackagedRendererProducesMathML() async throws {
        let formula = #"\frac{a}{b}"#
        let (webView, height) = await render(formula)
        XCTAssertNotNil(height)
        let annotation = try await webView.evaluateJavaScript("document.querySelector('#formula annotation').textContent")
        XCTAssertEqual(annotation as? String, formula)
    }

    @MainActor
    func testPackagedRendererRejectsMalformedInput() async {
        let (_, height) = await render(#"\frac{"#)
        XCTAssertNil(height)
    }

    @MainActor
    func testPackagedRendererDoesNotCreateLinks() async throws {
        let (webView, _) = await render(#"\href{https://example.invalid}{X}"#)
        let count = try await webView.evaluateJavaScript("document.querySelectorAll('#formula a, #formula [href], #formula [src]').length")
        XCTAssertEqual((count as? NSNumber)?.intValue, 0)
    }

    @MainActor
    private func render(_ formula: String) async -> (WKWebView, CGFloat?) {
        let completion = expectation(description: "Bundled KaTeX finished")
        var height: CGFloat?
        let request = LatexRenderRequest(formula: formula, fontSize: 17, foreground: "#000000")
        let coordinator = LatexWebView.Coordinator(request: request) { result in
            height = result
            completion.fulfill()
        }
        let webView = LatexWebView.makeWebView(coordinator: coordinator)
        webView.frame = CGRect(x: 0, y: 0, width: 320, height: 1)
        await fulfillment(of: [completion], timeout: 12)
        coordinator.cancel()
        webView.navigationDelegate = nil
        return (webView, height)
    }
}
