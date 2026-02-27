import Foundation

struct RepoStatus: Identifiable, Hashable {
    var id: String { config.id }
    let config: RepoConfig
    var defaultBranchCI: CIStatus = .unknown
    var myPRs: [PullRequestInfo] = []
    var myBranchRuns: [BranchRun] = []
    var reviewRequests: [PullRequestInfo] = []
    var lastUpdated: Date = .distantPast

    var issueCount: Int {
        var count = 0
        if defaultBranchCI == .failure { count += 1 }
        count += myPRs.filter { $0.ciStatus == .failure }.count
        count += myBranchRuns.filter { $0.status == .failure }.count
        count += reviewRequests.count
        return count
    }
}
