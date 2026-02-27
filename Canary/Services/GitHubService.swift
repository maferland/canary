import Foundation

actor GitHubService {
    static let shared = GitHubService()

    private let session: URLSession
    private var etags: [URL: String] = [:]

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
    }

    private func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    private func authorizedRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        if let token = KeychainService.loadToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        if let etag = etags[url] {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        return request
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T? {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GitHubServiceError.invalidResponse
        }

        if let remaining = http.value(forHTTPHeaderField: "X-RateLimit-Remaining"),
           let count = Int(remaining), count < 10 {
            print("[GitHubService] Warning: rate limit low — \(count) requests remaining")
        }

        if http.statusCode == 304 {
            return nil
        }

        guard (200..<300).contains(http.statusCode) else {
            throw GitHubServiceError.httpError(http.statusCode)
        }

        if let etag = http.value(forHTTPHeaderField: "ETag"), let url = request.url {
            etags[url] = etag
        }

        return try decoder().decode(T.self, from: data)
    }

    func fetchUser() async throws -> GitHubUser {
        let url = URL(string: "https://api.github.com/user")!
        let request = authorizedRequest(url: url)
        guard let user: GitHubUser = try await perform(request) else {
            throw GitHubServiceError.dataUnchanged
        }
        return user
    }

    func fetchWorkflowRuns(owner: String, repo: String, branch: String) async throws -> [WorkflowRun] {
        var components = URLComponents(string: "https://api.github.com/repos/\(owner)/\(repo)/actions/runs")!
        components.queryItems = [
            URLQueryItem(name: "branch", value: branch),
            URLQueryItem(name: "per_page", value: "5"),
        ]
        let url = components.url!
        let request = authorizedRequest(url: url)
        guard let response: WorkflowRunsResponse = try await perform(request) else {
            return []
        }
        return response.workflowRuns
    }

    func fetchPullRequests(owner: String, repo: String) async throws -> [PullRequest] {
        var components = URLComponents(string: "https://api.github.com/repos/\(owner)/\(repo)/pulls")!
        components.queryItems = [
            URLQueryItem(name: "state", value: "open"),
            URLQueryItem(name: "sort", value: "updated"),
        ]
        let url = components.url!
        let request = authorizedRequest(url: url)
        guard let prs: [PullRequest] = try await perform(request) else {
            return []
        }
        return prs
    }

    func fetchMyWorkflowRuns(owner: String, repo: String, actor: String) async throws -> [WorkflowRun] {
        var components = URLComponents(string: "https://api.github.com/repos/\(owner)/\(repo)/actions/runs")!
        components.queryItems = [
            URLQueryItem(name: "actor", value: actor),
            URLQueryItem(name: "per_page", value: "10"),
        ]
        let url = components.url!
        let request = authorizedRequest(url: url)
        guard let response: WorkflowRunsResponse = try await perform(request) else {
            return []
        }
        return response.workflowRuns
    }

    func searchRepositories(query: String) async throws -> [GitHubRepo] {
        var components = URLComponents(string: "https://api.github.com/search/repositories")!
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        let url = components.url!
        let request = authorizedRequest(url: url)
        guard let response: GitHubSearchReposResponse = try await perform(request) else {
            return []
        }
        return response.items
    }

    static func searchRepositories(query: String) async throws -> [GitHubRepo] {
        try await shared.searchRepositories(query: query)
    }
}

enum GitHubServiceError: LocalizedError {
    case invalidResponse
    case httpError(Int)
    case dataUnchanged

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Invalid response from GitHub API"
        case .httpError(let code): return "GitHub API error: HTTP \(code)"
        case .dataUnchanged: return "Data unchanged (304)"
        }
    }
}
