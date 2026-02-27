import XCTest
@testable import Canary

@MainActor
final class ConfigStoreTests: XCTestCase {

    func testDefaultValues() {
        let store = ConfigStore()
        // On fresh init (or no file), defaults apply
        XCTAssertEqual(store.pollInterval, Constants.defaultPollInterval)
    }

    func testAddRepo() {
        let store = ConfigStore()
        store.repos = []
        store.addRepo(owner: "apple", name: "swift")
        XCTAssertEqual(store.repos.count, 1)
        XCTAssertEqual(store.repos[0].owner, "apple")
        XCTAssertEqual(store.repos[0].name, "swift")
    }

    func testAddMultipleRepos() {
        let store = ConfigStore()
        store.repos = []
        store.addRepo(owner: "apple", name: "swift")
        store.addRepo(owner: "apple", name: "swift-package-manager")
        XCTAssertEqual(store.repos.count, 2)
    }

    func testRemoveRepo() {
        let store = ConfigStore()
        store.repos = []
        store.addRepo(owner: "apple", name: "swift")
        store.addRepo(owner: "apple", name: "swift-package-manager")
        store.removeRepo(id: "apple/swift")
        XCTAssertEqual(store.repos.count, 1)
        XCTAssertEqual(store.repos[0].name, "swift-package-manager")
    }

    func testRemoveNonExistentRepoIsNoop() {
        let store = ConfigStore()
        store.repos = []
        store.addRepo(owner: "apple", name: "swift")
        store.removeRepo(id: "nonexistent/repo")
        XCTAssertEqual(store.repos.count, 1)
    }

    func testRepoConfigDefaults() {
        let config = RepoConfig(owner: "test", name: "repo")
        XCTAssertTrue(config.watchMainCI)
        XCTAssertTrue(config.watchMyPRs)
        XCTAssertTrue(config.watchMyBranches)
        XCTAssertTrue(config.watchReviewRequests)
        XCTAssertTrue(config.notifyOnFailure)
        XCTAssertTrue(config.notifyOnReviewRequest)
    }

    func testRepoConfigID() {
        let config = RepoConfig(owner: "apple", name: "swift")
        XCTAssertEqual(config.id, "apple/swift")
    }

    func testUpdateRepo() {
        let store = ConfigStore()
        store.repos = []
        store.addRepo(owner: "apple", name: "swift")
        var updated = store.repos[0]
        updated.watchMainCI = false
        store.updateRepo(updated)
        XCTAssertFalse(store.repos[0].watchMainCI)
    }

    func testSaveLoadRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let configURL = tempDir.appendingPathComponent("repos.json")

        struct ConfigFile: Codable {
            var repos: [RepoConfig]
            var pollInterval: TimeInterval
        }

        let original = ConfigFile(
            repos: [
                RepoConfig(owner: "apple", name: "swift"),
                RepoConfig(owner: "vapor", name: "vapor"),
            ],
            pollInterval: 120
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let data = try encoder.encode(original)
        try data.write(to: configURL)

        let loaded = try JSONDecoder().decode(ConfigFile.self, from: Data(contentsOf: configURL))
        XCTAssertEqual(loaded.repos.count, 2)
        XCTAssertEqual(loaded.repos[0].owner, "apple")
        XCTAssertEqual(loaded.repos[1].owner, "vapor")
        XCTAssertEqual(loaded.pollInterval, 120)
    }
}
