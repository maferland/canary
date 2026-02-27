import Foundation
import Combine

private struct ConfigFile: Codable {
    var repos: [RepoConfig]
    var pollInterval: TimeInterval
}

@MainActor
final class ConfigStore: ObservableObject {
    @Published var repos: [RepoConfig] = []
    @Published var pollInterval: TimeInterval = Constants.defaultPollInterval

    init() {
        load()
    }

    private func load() {
        let fm = FileManager.default
        let dir = Constants.configDirectory
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        guard fm.fileExists(atPath: Constants.reposConfigFile.path),
              let data = try? Data(contentsOf: Constants.reposConfigFile)
        else { return }

        let decoder = JSONDecoder()
        if let config = try? decoder.decode(ConfigFile.self, from: data) {
            repos = config.repos
            pollInterval = config.pollInterval
        }
    }

    func save() {
        let config = ConfigFile(repos: repos, pollInterval: pollInterval)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        guard let data = try? encoder.encode(config) else { return }
        try? data.write(to: Constants.reposConfigFile, options: .atomic)
    }

    func addRepo(owner: String, name: String) {
        let repo = RepoConfig(owner: owner, name: name)
        repos.append(repo)
        save()
    }

    func removeRepo(id: String) {
        repos.removeAll { $0.id == id }
        save()
    }

    func updateRepo(_ updated: RepoConfig) {
        guard let index = repos.firstIndex(where: { $0.id == updated.id }) else { return }
        repos[index] = updated
        save()
    }
}
