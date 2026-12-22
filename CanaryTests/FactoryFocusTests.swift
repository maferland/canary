import XCTest
@testable import Canary

final class FactoryFocusTests: XCTestCase {
    private func task(_ id: String, _ state: String, _ priority: String = "normal") -> FactoryTask {
        FactoryTask(id: id, project: "Project", state: state, priority: priority, revision: "abc", title: id)
    }

    func testOnlyHumanDecisionsCountAndPriorityIsStable() {
        var feed = FactoryFocus()
        feed.include(task("first", "blocked_by_human")) { _ in false }
        feed.include(task("second", "awaiting_owner_decision", "high")) { _ in false }
        feed.include(task("third", "awaiting_evidence_decision")) { _ in false }
        for state in ["worker_running", "changes_requested", "ready", "verification_failed", "queued", "declined"] {
            feed.include(task(state, state, "high")) { _ in false }
        }
        XCTAssertEqual(feed.decisions.map(\.id), ["second", "first", "third"])
        XCTAssertEqual(feed.activity.map(\.id), ["worker_running", "queued"])
        XCTAssertTrue(feed.delivered.isEmpty)
    }

    func testResolvedContextAppliesOnlyToExactRevision() {
        let resolved = FactoryConfig.Context(revision: "abc", title: nil, question: nil, pr: nil, resolved: true)
        var feed = FactoryFocus()
        var item = task("same", "awaiting_owner_decision")
        feed.include(item, context: resolved) { _ in true }
        XCTAssertTrue(feed.decisions.isEmpty)
        item.revision = "next"
        feed.include(item, context: resolved) { _ in true }
        XCTAssertEqual(feed.decisions.count, 1)
    }

    func testContextOnlyPRRequiresFreshnessCheck() {
        var feed = FactoryFocus()
        let item = task("one", "awaiting_owner_decision")
        let pr = "https://github.com/owner/project/pull/42"
        let context = FactoryConfig.Context(revision: "abc", title: nil, question: nil, pr: pr, resolved: nil)
        var checked: [String?] = []
        for isCurrent in [false, true] {
            feed.include(item, context: context) { candidate in
                checked.append(candidate.pr)
                return isCurrent
            }
            XCTAssertEqual(feed.decisions.count, isCurrent ? 1 : 0)
        }
        XCTAssertEqual(checked, [pr, pr])
        XCTAssertEqual(feed.decisions.first?.link?.absoluteString, pr)
    }

    func testNoStaleDecisionOrUnsafeLink() {
        var feed = FactoryFocus()
        var item = task("one", "awaiting_owner_decision")
        item.pr = "https://github.com/owner/project/pull/42"
        feed.include(item) { _ in false }
        feed.include(item) { _ in throw CocoaError(.fileReadUnknown) }
        item.pr = "https://github.com@example.net/owner/project/pull/42"
        feed.include(item) { _ in XCTFail("Unexpected request"); return true }
        XCTAssertTrue(feed.decisions.isEmpty)
        XCTAssertEqual(feed.unavailable, 2)
    }

    func testScanFreshnessAcceptsFractionalSeconds() throws {
        let scan = FactoryFocus.Triage(repositories: [], checked_prs: 0, observed_at: "2026-01-01T00:00:00.123456Z",
                                       unconfirmed_checks: 0, state: "idle")
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-01-01T00:03:00Z"))
        XCTAssertTrue(scan.isRecent(at: now))
        XCTAssertFalse(scan.isRecent(at: now.addingTimeInterval(901)))
    }

    func testChangedGalleryCannotBeOpened() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".html")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("abc".utf8).write(to: file)
        let context = FactoryConfig.Context(revision: "abc", title: nil, question: nil, pr: nil, resolved: nil,
                                            gallery: file.path, sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        var feed = FactoryFocus()
        feed.include(task("one", "awaiting_owner_decision"), context: context) { _ in true }
        let item = try XCTUnwrap(feed.decisions.first)
        XCTAssertEqual(item.galleryURL(), file.resolvingSymlinksInPath())
        try Data("changed".utf8).write(to: file)
        XCTAssertNil(item.galleryURL())
    }
}
