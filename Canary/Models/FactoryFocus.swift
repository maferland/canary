import CryptoKit
import Foundation

struct FactoryConfig: Decodable {
    struct Context: Decodable {
        let revision: String
        let title: String?
        let question: String?
        let pr: String?
        let resolved: Bool?
        var gallery: String? = nil
        var sha256: String? = nil
    }

    let sources: [FactorySource]
    let context: [String: Context]?
    let receipts: [String]?
    let parked: String?
    let triage: String?
}

struct FocusItem: Identifiable {
    let task: FactoryTask
    let title: String
    let question: String?
    let link: URL?
    var gallery: FactoryConfig.Context? = nil
    var id: String { task.id }
    var project: String { task.project.prefix(1).uppercased() + task.project.dropFirst() }

    func galleryURL() -> URL? {
        guard let path = gallery?.gallery, path.hasPrefix("/"), let digest = gallery?.sha256 else { return nil }
        let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard file.pathExtension == "html",
              let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              info.isRegularFile == true, let size = info.fileSize, size <= 2_000_000,
              let data = try? Data(contentsOf: file),
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == digest else { return nil }
        return file
    }

    static func pullRequest(_ text: String) -> URL? {
        guard text.range(of: #"\Ahttps://github\.com/[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+/pull/[1-9][0-9]*\z"#, options: .regularExpression) != nil else { return nil }
        return URL(string: text)
    }
}

struct FactoryFocus {
    struct Triage: Decodable {
        struct Repo: Decodable { let repository: String }
        let repositories: [Repo]
        let checked_prs: Int
        let observed_at: String
        let unconfirmed_checks: Int
        let state: String

        func isRecent(at now: Date) -> Bool {
            let parser = ISO8601DateFormatter()
            parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            guard let date = parser.date(from: observed_at) ?? ISO8601DateFormatter().date(from: observed_at) else { return false }
            return (0...900).contains(now.timeIntervalSince(date))
        }
    }

    private struct Ledger: Decodable {
        struct Entry: Decodable {
            let project: String
            let title: String
            let state: String
            let resume_condition: String
        }
        let items: [Entry]
    }

    private struct Receipt: Decodable {
        let state: String
        let pr: String
        let candidate_sha: String
        let pr_head_sha: String
        let merge_sha: String
    }

    var decisions: [FocusItem] = []
    var activity: [FocusItem] = []
    var delivered: [FocusItem] = []
    var parked: [FocusItem] = []
    var unavailable = 0
    var triage: Triage?
    let updated = Date()

    static func load(config: FactoryConfig, reader: FactoryReader) -> FactoryFocus {
        var feed = FactoryFocus()
        var seen = Set<String>()
        var receipts: [Receipt] = []
        for path in config.receipts ?? [] {
            if let receipt = try? read(Receipt.self, path), receipt.state == "release_verified",
               receipt.candidate_sha == receipt.pr_head_sha, !receipt.merge_sha.isEmpty {
                receipts.append(receipt)
            } else {
                feed.unavailable += 1
            }
        }
        for source in config.sources {
            do {
                let snapshot = try reader.snapshot(source)
                feed.unavailable += snapshot.unavailable
                for task in snapshot.tasks where seen.insert(task.id).inserted {
                    let context = config.context?[task.id]
                    if let context, context.pr != nil, context.revision != task.revision,
                       task.state == "awaiting_owner_decision", task.pr == nil {
                        feed.unavailable += 1
                        continue
                    }
                    let current = context?.revision == task.revision ? context : nil
                    let receipt = receipts.first { $0.candidate_sha == task.revision && $0.pr == (task.pr ?? current?.pr) }
                    feed.include(task, context: current, delivered: receipt != nil) {
                        try reader.isCurrent($0, in: source)
                    }
                }
            } catch {
                feed.unavailable += 1
            }
        }
        if let path = config.parked {
            if let ledger = try? read(Ledger.self, path) {
                for (index, entry) in ledger.items.enumerated() where entry.state == "blocked_by_human" {
                    let task = FactoryTask(id: "parked-\(index)", project: entry.project, state: "parked",
                                           priority: "low", title: entry.title)
                    feed.parked.append(FocusItem(task: task, title: entry.title, question: entry.resume_condition, link: nil))
                }
            } else { feed.unavailable += 1 }
        }
        if let path = config.triage {
            feed.triage = try? read(Triage.self, path)
            if feed.triage == nil { feed.unavailable += 1 }
        }
        if config.sources.isEmpty { feed.unavailable += 1 }
        return feed
    }

    private static func read<T: Decodable>(_ type: T.Type, _ path: String) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: URL(fileURLWithPath: path)))
    }

    mutating func include(_ task: FactoryTask, context: FactoryConfig.Context? = nil,
                          delivered verified: Bool = false, check: (FactoryTask) throws -> Bool) {
        let pinned = context?.revision == task.revision ? context : nil
        guard pinned?.resolved != true else { return }
        var task = task
        task.pr = task.pr ?? pinned?.pr
        let link = task.pr.flatMap(FocusItem.pullRequest)
        let item = FocusItem(task: task, title: pinned?.title ?? task.title,
                             question: pinned?.question ?? task.question, link: link, gallery: pinned)
        switch task.state {
        case "ready" where verified && link != nil:
            delivered.append(item)
        case "worker_running", "worker_starting", "queued", "adjudicating":
            activity.append(item)
        case "blocked_by_human", "awaiting_owner_decision", "awaiting_evidence_decision":
            if task.state == "awaiting_owner_decision", task.pr != nil {
                do {
                    guard link != nil else { unavailable += 1; return }
                    guard try check(task) else { return }
                } catch {
                    unavailable += 1
                    return
                }
            }
            let rank = ["high": 0, "normal": 1, "low": 2]
            let index = decisions.firstIndex {
                rank[$0.task.priority, default: 1] > rank[task.priority, default: 1]
            }
            decisions.insert(item, at: index ?? decisions.endIndex)
        default:
            break
        }
    }
}
