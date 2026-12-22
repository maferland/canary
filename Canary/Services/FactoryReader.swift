import Darwin
import Foundation

struct FactorySource: Codable, Sendable {
    let store: String
    let manifest: String
}

struct FactoryTask: Codable, Sendable {
    let id: String
    let project: String
    let state: String
    let priority: String
    var revision: String? = nil
    let title: String
    var question: String? = nil
    var pr: String? = nil
}

struct FactorySnapshot: Codable, Sendable {
    let version: Int
    let tasks: [FactoryTask]
    let unavailable: Int
}

struct FactoryReader: Sendable {
    private enum Failure: Error { case unavailable, invalidResponse, timeout, tooLarge }

    private struct Delivery: Decodable {
        let state: String
        let localState: String
        let pr: String
        let candidateSha: String?
        let prHeadSha: String?
        let checksState: String?
    }

    private let executable: URL
    private let timeout: TimeInterval

    init(executable: URL, timeout: TimeInterval = 25) {
        self.executable = executable
        self.timeout = timeout
    }

    func snapshot(_ source: FactorySource) throws -> FactorySnapshot {
        let (data, status) = try run(["task", "focus", "-store", source.store, "-manifest", source.manifest])
        guard status == 0 else { throw Failure.unavailable }
        guard let value = try? JSONDecoder().decode(FactorySnapshot.self, from: data),
              value.version == 1, value.unavailable >= 0 else { throw Failure.invalidResponse }
        return value
    }

    func isCurrent(_ task: FactoryTask, in source: FactorySource) throws -> Bool {
        guard task.state == "awaiting_owner_decision" else { return false }
        guard let pr = task.pr, !pr.isEmpty, let revision = task.revision, !revision.isEmpty else {
            throw Failure.invalidResponse
        }
        let (data, status) = try run(["task", "delivery", "-store", source.store, "-id", task.id, "-pr", pr])
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard status == 0 || status == 1,
              let delivery = try? decoder.decode(Delivery.self, from: data),
              delivery.pr == pr, delivery.state != "unavailable" else { throw Failure.unavailable }
        guard delivery.state == "awaiting_local_gates", delivery.localState == task.state else { return false }
        guard status == 1, let candidate = delivery.candidateSha, let head = delivery.prHeadSha,
              let checks = delivery.checksState else { throw Failure.invalidResponse }
        return candidate == revision && head == revision && checks == "clear"
    }

    private func run(_ arguments: [String]) throws -> (Data, Int32) {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.environment = [
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        ]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        let deadline = DispatchTime.now() + timeout
        do { try process.run() } catch { throw Failure.unavailable }
        defer {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            try? pipe.fileHandleForReading.close()
        }

        var output = Data()
        var bytes = [UInt8](repeating: 0, count: 16_384)
        var fd = pollfd(fd: pipe.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
        while true {
            let now = DispatchTime.now()
            guard now < deadline else { throw Failure.timeout }
            let remaining = (deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000
            let result = poll(&fd, 1, Int32(clamping: remaining))
            if result < 0 && errno == EINTR { continue }
            guard result != 0 else { throw Failure.timeout }
            guard result > 0 else { throw Failure.unavailable }
            let count = Darwin.read(fd.fd, &bytes, bytes.count)
            if count < 0 && errno == EINTR { continue }
            guard count >= 0 else { throw Failure.unavailable }
            if count == 0 { break }
            guard output.count + count <= 2 * 1024 * 1024 else { throw Failure.tooLarge }
            output.append(contentsOf: bytes.prefix(count))
        }
        guard finished.wait(timeout: deadline) == .success else { throw Failure.timeout }
        guard process.terminationReason == .exit else { throw Failure.unavailable }
        return (output, process.terminationStatus)
    }
}
