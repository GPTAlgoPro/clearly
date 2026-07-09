import XCTest
@testable import ClearlyCore

final class PreviewGracefulDegradationTests: XCTestCase {
    func testMermaidScriptOmittedWithoutMermaidFence() {
        let html = MarkdownRenderer.renderHTML("# Hello\n\nNo diagrams here.")
        XCTAssertEqual(MermaidSupport.scriptHTML(for: html), "")
    }

    func testMermaidScriptInjectedForMermaidFence() {
        let html = MarkdownRenderer.renderHTML("""
        ```mermaid
        graph TD
          A --> B
        ```
        """)
        XCTAssertTrue(html.contains("language-mermaid"), html)
        let script = MermaidSupport.scriptHTML(for: html)
        XCTAssertTrue(script.contains("mermaid.run"), script)
        XCTAssertTrue(script.contains(".catch("), script)
        XCTAssertTrue(script.contains("mermaid-fallback"), script)
    }

    func testOrdinaryMarkdownStillRendersWithoutFallbackShell() {
        let html = MarkdownRenderer.renderHTML("# Title\n\n> quote\n\n`code`")
        XCTAssertTrue(html.contains("<h1"), html)
        XCTAssertTrue(html.contains("<blockquote"), html)
        XCTAssertFalse(html.contains("render-fallback"), html)
    }

    func testInlineMathStillMarkedForKaTeX() {
        let html = MarkdownRenderer.renderHTML("Euler: $e^{i\\\\pi} + 1 = 0$")
        XCTAssertTrue(html.contains(#"<span class="math-inline">"#), html)
    }
}
