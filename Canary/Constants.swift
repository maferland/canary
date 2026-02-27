import Foundation

enum Constants {
    static let version = "0.1.0"
    static let bundleID = "com.maferland.canary"
    static let githubOAuthClientID = "Ov23liiHBNteElufPqQ1"
    static let githubOAuthScope = "repo"
    static let keychainService = "com.maferland.canary"
    static let keychainAccount = "github-token"
    static let configDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/canary")
    static let reposConfigFile = configDirectory.appendingPathComponent("repos.json")
    static let defaultPollInterval: TimeInterval = 300 // 5 min
    static let minPollInterval: TimeInterval = 60      // 1 min
    static let maxPollInterval: TimeInterval = 1800    // 30 min
}
