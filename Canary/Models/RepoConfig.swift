import Foundation

struct RepoConfig: Codable, Identifiable, Hashable {
    var id: String { "\(owner)/\(name)" }
    let owner: String
    let name: String
    var watchMainCI: Bool = true
    var watchMyPRs: Bool = true
    var watchMyBranches: Bool = true
    var watchReviewRequests: Bool = true
    var notifyOnFailure: Bool = true
    var notifyOnReviewRequest: Bool = true
}
