import Foundation
import Combine

@MainActor
final class PollingService: ObservableObject {
    @Published var repoStatuses: [RepoStatus] = []
    @Published var lastUpdated: Date?

    var totalIssueCount: Int {
        repoStatuses.reduce(0) { $0 + $1.issueCount }
    }

    private var timer: Timer?
    private var username: String?
    private weak var configStore: ConfigStore?
    var notificationsEnabled = true
    private let notificationService = NotificationService()

    func start(configStore: ConfigStore) {
        self.configStore = configStore
        Task {
            await fetchUsername()
            await poll()
            scheduleTimer()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        configStore = nil
    }

    func refreshNow() {
        Task { await poll() }
    }

    private func scheduleTimer() {
        guard let configStore else { return }
        timer?.invalidate()
        timer = Timer.scheduledTimer(
            withTimeInterval: configStore.pollInterval,
            repeats: true
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                await self.poll()
            }
        }
    }

    private func fetchUsername() async {
        if let cached = UserDefaults.standard.string(forKey: "github_username") {
            username = cached
            return
        }
        do {
            let user = try await GitHubService.shared.fetchUser()
            username = user.login
            UserDefaults.standard.set(user.login, forKey: "github_username")
        } catch {
            print("[PollingService] Failed to fetch username: \(error)")
        }
    }

    private func poll() async {
        guard let configStore else { return }
        notificationService.resetCycle()

        var newStatuses: [RepoStatus] = []

        await withTaskGroup(of: RepoStatus?.self) { group in
            for config in configStore.repos {
                group.addTask { [weak self] in
                    guard let self else { return nil }
                    return await self.fetchRepoStatus(config: config)
                }
            }
            for await result in group {
                if let status = result {
                    newStatuses.append(status)
                }
            }
        }

        newStatuses.sort { $0.config.id < $1.config.id }

        if notificationsEnabled {
            notificationService.checkAndNotify(old: repoStatuses, new: newStatuses, configs: configStore.repos)
        }

        repoStatuses = newStatuses
        lastUpdated = Date()
    }

    private func fetchRepoStatus(config: RepoConfig) async -> RepoStatus {
        var status = RepoStatus(config: config)

        async let defaultBranchRunsTask: [WorkflowRun]? = config.watchMainCI
            ? (try? await GitHubService.shared.fetchWorkflowRuns(
                owner: config.owner, repo: config.name, branch: "main"))
            : nil

        async let prsTask: [PullRequest]? = (config.watchMyPRs || config.watchReviewRequests)
            ? (try? await GitHubService.shared.fetchPullRequests(
                owner: config.owner, repo: config.name))
            : nil

        async let myBranchRunsTask: [WorkflowRun]? = config.watchMyBranches
            ? (try? await GitHubService.shared.fetchMyWorkflowRuns(
                owner: config.owner, repo: config.name, actor: username ?? ""))
            : nil

        let (defaultBranchRuns, prs, myBranchRuns) = await (
            defaultBranchRunsTask,
            prsTask,
            myBranchRunsTask
        )

        if let runs = defaultBranchRuns, let latest = runs.first {
            status.defaultBranchCI = ciStatus(from: latest)
        }

        if let prs = prs {
            let login = username ?? ""
            if config.watchMyPRs {
                status.myPRs = prs
                    .filter { $0.user.login == login }
                    .map { pullRequestInfo(from: $0) }
            }
            if config.watchReviewRequests {
                status.reviewRequests = prs
                    .filter { pr in pr.requestedReviewers.contains { $0.login == login } }
                    .map { pullRequestInfo(from: $0) }
            }
        }

        if let runs = myBranchRuns {
            status.myBranchRuns = runs.map { branchRun(from: $0) }
        }

        status.lastUpdated = Date()
        return status
    }

    private func ciStatus(from run: WorkflowRun) -> CIStatus {
        guard let conclusion = run.conclusion else { return .pending }
        switch conclusion {
        case "success": return .success
        case "failure", "timed_out", "cancelled": return .failure
        default: return .unknown
        }
    }

    private func pullRequestInfo(from pr: PullRequest) -> PullRequestInfo {
        PullRequestInfo(
            id: pr.id,
            number: pr.number,
            title: pr.title,
            url: pr.htmlURL,
            ciStatus: .unknown,
            reviewState: .none,
            updatedAt: pr.updatedAt
        )
    }

    private func branchRun(from run: WorkflowRun) -> BranchRun {
        BranchRun(
            id: run.id,
            branch: run.headBranch,
            status: ciStatus(from: run),
            workflowName: run.name,
            url: run.htmlURL,
            updatedAt: run.updatedAt
        )
    }
}
