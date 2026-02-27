import XCTest
@testable import Canary

final class PollingServiceTests: XCTestCase {

    // MARK: - CIStatus mapping

    func testCIStatusFromConclusion() {
        let cases: [(String?, CIStatus)] = [
            ("success", .success),
            ("failure", .failure),
            ("timed_out", .failure),
            ("cancelled", .failure),
            ("skipped", .unknown),
            ("neutral", .unknown),
            (nil, .pending),
        ]
        for (conclusion, expected) in cases {
            let status = ciStatus(from: conclusion)
            XCTAssertEqual(status, expected, "conclusion '\(conclusion ?? "nil")' should map to \(expected)")
        }
    }

    // MARK: - issueCount

    func testIssueCountAllClear() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var repoStatus = RepoStatus(config: config)
        repoStatus.defaultBranchCI = .success
        repoStatus.myPRs = []
        repoStatus.myBranchRuns = []
        repoStatus.reviewRequests = []
        XCTAssertEqual(repoStatus.issueCount, 0)
    }

    func testIssueCountDefaultBranchFailure() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var repoStatus = RepoStatus(config: config)
        repoStatus.defaultBranchCI = .failure
        XCTAssertEqual(repoStatus.issueCount, 1)
    }

    func testIssueCountPRFailures() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var repoStatus = RepoStatus(config: config)
        repoStatus.defaultBranchCI = .success
        repoStatus.myPRs = [
            makePRInfo(ciStatus: .failure),
            makePRInfo(ciStatus: .success),
            makePRInfo(ciStatus: .failure),
        ]
        XCTAssertEqual(repoStatus.issueCount, 2)
    }

    func testIssueCountReviewRequests() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var repoStatus = RepoStatus(config: config)
        repoStatus.defaultBranchCI = .success
        repoStatus.reviewRequests = [
            makePRInfo(ciStatus: .unknown),
            makePRInfo(ciStatus: .unknown),
        ]
        XCTAssertEqual(repoStatus.issueCount, 2)
    }

    func testIssueCountBranchRunFailures() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var repoStatus = RepoStatus(config: config)
        repoStatus.defaultBranchCI = .success
        repoStatus.myBranchRuns = [
            makeBranchRun(status: .failure),
            makeBranchRun(status: .pending),
        ]
        XCTAssertEqual(repoStatus.issueCount, 1)
    }

    func testIssueCountCombined() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var repoStatus = RepoStatus(config: config)
        repoStatus.defaultBranchCI = .failure
        repoStatus.myPRs = [makePRInfo(ciStatus: .failure)]
        repoStatus.myBranchRuns = [makeBranchRun(status: .failure)]
        repoStatus.reviewRequests = [makePRInfo(ciStatus: .unknown), makePRInfo(ciStatus: .unknown)]
        XCTAssertEqual(repoStatus.issueCount, 5)
    }

    // MARK: - RepoStatus building

    func testRepoStatusDefaultBranchCIFromWorkflowRun() {
        let config = RepoConfig(owner: "owner", name: "repo")
        var status = RepoStatus(config: config)
        status.defaultBranchCI = ciStatus(from: "success")
        XCTAssertEqual(status.defaultBranchCI, .success)
    }

    func testRepoStatusID() {
        let config = RepoConfig(owner: "apple", name: "swift")
        let status = RepoStatus(config: config)
        XCTAssertEqual(status.id, "apple/swift")
    }

    // MARK: - Helpers

    private func ciStatus(from conclusion: String?) -> CIStatus {
        guard let conclusion else { return .pending }
        switch conclusion {
        case "success": return .success
        case "failure", "timed_out", "cancelled": return .failure
        default: return .unknown
        }
    }

    private func makePRInfo(ciStatus: CIStatus) -> PullRequestInfo {
        PullRequestInfo(
            id: Int.random(in: 1...100_000),
            number: Int.random(in: 1...1000),
            title: "PR",
            url: URL(string: "https://github.com/owner/repo/pull/1")!,
            ciStatus: ciStatus,
            reviewState: .none,
            updatedAt: Date()
        )
    }

    private func makeBranchRun(status: CIStatus) -> BranchRun {
        BranchRun(
            id: Int.random(in: 1...100_000),
            branch: "feature",
            status: status,
            workflowName: "CI",
            url: URL(string: "https://github.com/owner/repo/actions/runs/1")!,
            updatedAt: Date()
        )
    }
}
