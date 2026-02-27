import XCTest
@testable import Canary

final class GitHubServiceTests: XCTestCase {

    private let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    func testWorkflowRunDecoding() throws {
        let json = """
        {
            "id": 1234567890,
            "name": "CI",
            "status": "completed",
            "conclusion": "success",
            "html_url": "https://github.com/owner/repo/actions/runs/1234567890",
            "head_branch": "main",
            "updated_at": "2025-01-01T12:00:00Z",
            "actor": { "login": "octocat" }
        }
        """.data(using: .utf8)!

        let run = try decoder().decode(WorkflowRun.self, from: json)
        XCTAssertEqual(run.id, 1234567890)
        XCTAssertEqual(run.name, "CI")
        XCTAssertEqual(run.status, "completed")
        XCTAssertEqual(run.conclusion, "success")
        XCTAssertEqual(run.headBranch, "main")
        XCTAssertEqual(run.actor?.login, "octocat")
    }

    func testWorkflowRunNullableFields() throws {
        let json = """
        {
            "id": 42,
            "name": "CI",
            "status": null,
            "conclusion": null,
            "html_url": "https://github.com/owner/repo/actions/runs/42",
            "head_branch": "main",
            "updated_at": "2025-01-01T12:00:00Z",
            "actor": null
        }
        """.data(using: .utf8)!

        let run = try decoder().decode(WorkflowRun.self, from: json)
        XCTAssertEqual(run.id, 42)
        XCTAssertEqual(run.name, "CI")
        XCTAssertNil(run.conclusion)
        XCTAssertNil(run.actor)
    }

    func testWorkflowRunsResponseDecoding() throws {
        let json = """
        {
            "total_count": 2,
            "workflow_runs": [
                {
                    "id": 1,
                    "name": "CI",
                    "status": "completed",
                    "conclusion": "failure",
                    "html_url": "https://github.com/owner/repo/actions/runs/1",
                    "head_branch": "main",
                    "updated_at": "2025-01-01T12:00:00Z",
                    "actor": { "login": "user" }
                },
                {
                    "id": 2,
                    "name": "Release",
                    "status": "in_progress",
                    "conclusion": null,
                    "html_url": "https://github.com/owner/repo/actions/runs/2",
                    "head_branch": "main",
                    "updated_at": "2025-01-02T12:00:00Z",
                    "actor": { "login": "bot" }
                }
            ]
        }
        """.data(using: .utf8)!

        let response = try decoder().decode(WorkflowRunsResponse.self, from: json)
        XCTAssertEqual(response.totalCount, 2)
        XCTAssertEqual(response.workflowRuns.count, 2)
        XCTAssertEqual(response.workflowRuns[0].conclusion, "failure")
        XCTAssertNil(response.workflowRuns[1].conclusion)
    }

    func testPullRequestDecoding() throws {
        let json = """
        {
            "id": 999,
            "number": 42,
            "title": "Fix something",
            "html_url": "https://github.com/owner/repo/pull/42",
            "state": "open",
            "updated_at": "2025-01-01T12:00:00Z",
            "user": {
                "login": "octocat",
                "id": 1,
                "avatar_url": "https://avatars.githubusercontent.com/u/1"
            },
            "requested_reviewers": [
                {
                    "login": "reviewer",
                    "id": 2,
                    "avatar_url": "https://avatars.githubusercontent.com/u/2"
                }
            ]
        }
        """.data(using: .utf8)!

        let pr = try decoder().decode(PullRequest.self, from: json)
        XCTAssertEqual(pr.id, 999)
        XCTAssertEqual(pr.number, 42)
        XCTAssertEqual(pr.title, "Fix something")
        XCTAssertEqual(pr.state, "open")
        XCTAssertEqual(pr.user.login, "octocat")
        XCTAssertEqual(pr.requestedReviewers.count, 1)
        XCTAssertEqual(pr.requestedReviewers[0].login, "reviewer")
    }

    func testPullRequestNoReviewers() throws {
        let json = """
        {
            "id": 1,
            "number": 1,
            "title": "Add feature",
            "html_url": "https://github.com/owner/repo/pull/1",
            "state": "open",
            "updated_at": "2025-01-01T12:00:00Z",
            "user": { "login": "dev", "id": 10, "avatar_url": "https://avatars.githubusercontent.com/u/10" },
            "requested_reviewers": []
        }
        """.data(using: .utf8)!

        let pr = try decoder().decode(PullRequest.self, from: json)
        XCTAssertTrue(pr.requestedReviewers.isEmpty)
    }

    func testGitHubUserDecoding() throws {
        let json = """
        {
            "login": "octocat",
            "id": 583231,
            "avatar_url": "https://avatars.githubusercontent.com/u/583231"
        }
        """.data(using: .utf8)!

        let user = try JSONDecoder().decode(GitHubUser.self, from: json)
        XCTAssertEqual(user.login, "octocat")
        XCTAssertEqual(user.id, 583231)
        XCTAssertEqual(user.avatarUrl, "https://avatars.githubusercontent.com/u/583231")
    }
}
