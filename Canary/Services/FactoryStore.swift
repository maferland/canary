import Combine
import Foundation

@MainActor
final class FactoryStore: ObservableObject {
    @Published private(set) var feed: FactoryFocus?
    @Published private(set) var refreshing = false
    @Published private(set) var failed = false
    let config: URL
    let enabled: Bool
    private let reader: FactoryReader
    private var timer: Timer?

    init() {
        config = Constants.configDirectory.appendingPathComponent("factory.json")
        let helper = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/codefactory")
        enabled = FileManager.default.isExecutableFile(atPath: helper.path)
        reader = FactoryReader(executable: helper)
    }

    func start() {
        guard enabled else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 120, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        guard enabled, !refreshing else { return }
        refreshing = true
        Task {
            let result = await Task.detached(priority: .utility) { [config, reader] () -> FactoryFocus? in
                guard let data = try? Data(contentsOf: config),
                      let settings = try? JSONDecoder().decode(FactoryConfig.self, from: data)
                else { return nil }
                return FactoryFocus.load(config: settings, reader: reader)
            }.value
            feed = result
            failed = result == nil
            refreshing = false
        }
    }
}
