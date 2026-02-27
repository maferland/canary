import Foundation

// MARK: - GitHub REST API response types

struct GitHubUser: Codable {
    let login: String
    let id: Int
    let avatarUrl: String

    enum CodingKeys: String, CodingKey {
        case login, id
        case avatarUrl = "avatar_url"
    }
}

struct WorkflowRunActor: Codable {
    let login: String
}

struct WorkflowRun: Codable, Identifiable {
    let id: Int
    let name: String
    let status: String?
    let conclusion: String?
    let htmlURL: URL
    let headBranch: String
    let updatedAt: Date
    let actor: WorkflowRunActor?

    enum CodingKeys: String, CodingKey {
        case id, name, status, conclusion, actor
        case htmlURL = "html_url"
        case headBranch = "head_branch"
        case updatedAt = "updated_at"
    }
}

struct WorkflowRunsResponse: Codable {
    let totalCount: Int
    let workflowRuns: [WorkflowRun]

    enum CodingKeys: String, CodingKey {
        case totalCount = "total_count"
        case workflowRuns = "workflow_runs"
    }
}

struct PullRequest: Codable, Identifiable {
    let id: Int
    let number: Int
    let title: String
    let htmlURL: URL
    let state: String
    let updatedAt: Date
    let user: GitHubUser
    let requestedReviewers: [GitHubUser]

    enum CodingKeys: String, CodingKey {
        case id, number, title, state, user
        case htmlURL = "html_url"
        case updatedAt = "updated_at"
        case requestedReviewers = "requested_reviewers"
    }
}

struct CheckSuite: Codable, Identifiable {
    let id: Int
    let status: String?
    let conclusion: String?
    let headBranch: String?

    enum CodingKeys: String, CodingKey {
        case id, status, conclusion
        case headBranch = "head_branch"
    }
}

struct CheckSuiteResponse: Codable {
    let totalCount: Int
    let checkSuites: [CheckSuite]

    enum CodingKeys: String, CodingKey {
        case totalCount = "total_count"
        case checkSuites = "check_suites"
    }
}

struct GitHubRepoOwner: Codable {
    let login: String
}

struct GitHubRepo: Codable, Identifiable {
    let id: Int
    let fullName: String
    let owner: GitHubRepoOwner
    let name: String
    let description: String?

    enum CodingKeys: String, CodingKey {
        case id, owner, name, description
        case fullName = "full_name"
    }
}

struct GitHubSearchReposResponse: Codable {
    let totalCount: Int
    let items: [GitHubRepo]

    enum CodingKeys: String, CodingKey {
        case totalCount = "total_count"
        case items
    }
}

// MARK: - App-level types

enum CIStatus: String, Hashable {
    case success, failure, pending, unknown
}

enum ReviewState: String, Hashable {
    case approved, changesRequested, pending, none
}

struct PullRequestInfo: Identifiable, Hashable {
    let id: Int
    let number: Int
    let title: String
    let url: URL
    let ciStatus: CIStatus
    let reviewState: ReviewState
    let updatedAt: Date
}

struct BranchRun: Identifiable, Hashable {
    let id: Int
    let branch: String
    let status: CIStatus
    let workflowName: String
    let url: URL
    let updatedAt: Date
}
