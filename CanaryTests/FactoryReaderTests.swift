import XCTest
@testable import Canary

final class FactoryReaderTests: XCTestCase {
    private let source = FactorySource(store: "/tmp/tasks and $(exit 1)", manifest: "/tmp/my queue.json")
    private let task = FactoryTask(
        id: "one", project: "Example", state: "awaiting_owner_decision", priority: "high",
        revision: "abc", title: "Review", pr: "https://github.com/example/project/pull/1"
    )

    private func fake(_ script: String, timeout: TimeInterval = 5) throws -> FactoryReader {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        try ("#!/bin/sh\nset -eu\n" + script + "\n").write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return FactoryReader(executable: url, timeout: timeout)
    }

    func testSnapshotPreservesPathsAndPartialCoverage() throws {
        let reader = try fake("""
        test "$#" -eq 6
        test "$1 $2 $3" = 'task focus -store'
        test "$4" = '\(source.store)'
        test "$5" = '-manifest'
        test "$6" = '\(source.manifest)'
        echo '{"version":1,"tasks":[{"id":"one","project":"Example","state":"blocked_by_human","priority":"high","title":"Layout","question":"Which order?"}],"unavailable":1}'
        """)
        let snapshot = try reader.snapshot(source)
        XCTAssertEqual(snapshot.tasks.first?.question, "Which order?")
        XCTAssertEqual(snapshot.unavailable, 1)
    }

    func testMalformedOrFailedSnapshotNeverLooksEmpty() throws {
        for script in [
            "echo 'broken'",
            #"echo '{"version":2,"tasks":[],"unavailable":0}'"#,
            #"echo '{"version":1,"tasks":[],"unavailable":0}'; exit 2"#
        ] {
            let reader = try fake(script)
            XCTAssertThrowsError(try reader.snapshot(source))
        }
    }

    private func delivery(state: String = "awaiting_local_gates", local: String = "awaiting_owner_decision",
                          candidate: String = "abc", head: String = "abc", checks: String = "clear",
                          status: Int = 1) throws -> FactoryReader {
        try fake("""
        test "$#" -eq 8
        test "$1 $2 $3" = 'task delivery -store'
        test "$4" = '\(source.store)'
        test "$5 $6 $7 $8" = '-id one -pr https://github.com/example/project/pull/1'
        echo '{"state":"\(state)","local_state":"\(local)","pr":"https://github.com/example/project/pull/1","candidate_sha":"\(candidate)","pr_head_sha":"\(head)","checks_state":"\(checks)"}'
        exit \(status)
        """)
    }

    func testCurrentDecisionRequiresExactCandidateAndClearOpenPR() throws {
        XCTAssertTrue(try delivery().isCurrent(task, in: source))
        XCTAssertFalse(try delivery(state: "merged").isCurrent(task, in: source))
        XCTAssertFalse(try delivery(state: "closed").isCurrent(task, in: source))
        XCTAssertFalse(try delivery(local: "ready").isCurrent(task, in: source))
        XCTAssertFalse(try delivery(candidate: "other").isCurrent(task, in: source))
        XCTAssertFalse(try delivery(head: "other").isCurrent(task, in: source))
        XCTAssertFalse(try delivery(checks: "blocked").isCurrent(task, in: source))
        XCTAssertThrowsError(try delivery(state: "unavailable", status: 2).isCurrent(task, in: source))
        XCTAssertThrowsError(try fake("echo '{}'; exit 1").isCurrent(task, in: source))
    }

    func testContextRevisionDrift() throws {
        let pr = "https://github.com/example/project/pull/1"
        let config = try JSONDecoder().decode(FactoryConfig.self, from: Data("""
        {
          "sources": [{"store": "\(source.store)", "manifest": "\(source.manifest)"}],
          "context": {"one": {"revision": "abc", "title": "Review", "question": null,
                                "pr": "\(pr)", "resolved": null}}
        }
        """.utf8))

        let matching = try fake("""
        if test "$1 $2 $3" = 'task focus -store'; then
            test "$#" -eq 6
            echo '{"version":1,"tasks":[{"id":"one","project":"Example","state":"awaiting_owner_decision","priority":"high","revision":"abc","title":"Review","pr":null}],"unavailable":0}'
        else
            test "$1 $2 $3" = 'task delivery -store'
            test "$4" = '\(source.store)'
            test "$5 $6 $7 $8" = '-id one -pr \(pr)'
            echo '{"state":"awaiting_local_gates","local_state":"awaiting_owner_decision","pr":"\(pr)","candidate_sha":"abc","pr_head_sha":"abc","checks_state":"clear"}'
            exit 1
        fi
        """)
        let current = FactoryFocus.load(config: config, reader: matching)
        XCTAssertEqual(current.decisions.count, 1)
        let decision = try XCTUnwrap(current.decisions.first)
        XCTAssertEqual(decision.task.pr, pr)
        XCTAssertEqual(decision.link?.absoluteString, pr)
        XCTAssertEqual(current.unavailable, 0)

        let drifted = try fake("""
        test "$1 $2 $3" = 'task focus -store'
        test "$#" -eq 6
        echo '{"version":1,"tasks":[{"id":"one","project":"Example","state":"awaiting_owner_decision","priority":"high","revision":"def","title":"Review","pr":null}],"unavailable":0}'
        """)
        let stale = FactoryFocus.load(config: config, reader: drifted)
        XCTAssertEqual(stale.decisions.count, 0)
        XCTAssertEqual(stale.unavailable, 1)
    }

    func testOutputAndRuntimeAreBounded() throws {
        let oversized = try fake("exec /bin/dd if=/dev/zero bs=65536 count=40")
        XCTAssertThrowsError(try oversized.snapshot(source))
        let stalled = try fake("exec /bin/sleep 10", timeout: 0.2)
        let start = Date()
        XCTAssertThrowsError(try stalled.snapshot(source))
        XCTAssertLessThan(Date().timeIntervalSince(start), 4)
    }
}
