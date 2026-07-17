import XCTest
import Combine
@testable import ClearlyCore

final class OutlineStateTests: XCTestCase {
    func testHeadingIDsAreStableAcrossReparses() {
        let state = OutlineState()
        let text = """
        # Title
        body
        ## Section
        more
        """

        let first = parseHeadingsSync(state, text: text)
        let second = parseHeadingsSync(state, text: text)

        XCTAssertEqual(first.map(\.id), second.map(\.id))
        XCTAssertEqual(first.count, 2)
        XCTAssertNotEqual(first[0].id, first[1].id)
    }

    func testHeadingIDChangesWhenTitleOrLocationChanges() {
        let state = OutlineState()
        let original = parseHeadingsSync(state, text: "# Alpha\n\n## Beta")
        let renamed = parseHeadingsSync(state, text: "# Alpha Renamed\n\n## Beta")
        let inserted = parseHeadingsSync(state, text: "prefix\n\n# Alpha\n\n## Beta")

        XCTAssertNotEqual(original[0].id, renamed[0].id)
        // Same title/level but shifted location → different id
        XCTAssertNotEqual(original[0].id, inserted[0].id)
    }

    func testSkipsHeadingsInsideFencedCode() {
        let state = OutlineState()
        let text = """
        # Real

        ```
        # Not A Heading
        ```

        ## Also Real
        """
        let headings = parseHeadingsSync(state, text: text)
        XCTAssertEqual(headings.map(\.title), ["Real", "Also Real"])
    }

    private func parseHeadingsSync(_ state: OutlineState, text: String) -> [HeadingItem] {
        let expectation = expectation(description: "outline parse")
        var result: [HeadingItem] = []
        let token = state.$headings
            .dropFirst()
            .sink { headings in
                result = headings
                expectation.fulfill()
            }
        state.parseHeadings(from: text)
        wait(for: [expectation], timeout: 2.0)
        token.cancel()
        return result
    }
}
