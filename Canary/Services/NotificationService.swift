import UserNotifications

final class NotificationService {
    private var notifiedEventIDs: Set<String> = []

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .sound, .badge]
        ) { granted, error in
            if let error {
                print("[NotificationService] Permission error: \(error)")
            }
        }
    }

    func resetCycle() {
        notifiedEventIDs.removeAll()
    }

    func checkAndNotify(old: [RepoStatus], new: [RepoStatus], configs: [RepoConfig]) {
        let oldMap = Dictionary(uniqueKeysWithValues: old.map { ($0.config.id, $0) })
        let configMap = Dictionary(uniqueKeysWithValues: configs.map { ($0.id, $0) })

        for newStatus in new {
            guard let config = configMap[newStatus.config.id] else { continue }
            let oldStatus = oldMap[newStatus.config.id]

            if config.notifyOnFailure {
                checkCIFailures(old: oldStatus, new: newStatus)
            }

            if config.notifyOnReviewRequest {
                checkReviewRequests(old: oldStatus, new: newStatus)
            }
        }
    }

    private func checkCIFailures(old: RepoStatus?, new: RepoStatus) {
        let repoID = new.config.id

        if new.defaultBranchCI == .failure {
            let oldCI = old?.defaultBranchCI ?? .unknown
            if oldCI != .failure {
                let eventID = "ci-failure:\(repoID):default-branch"
                sendIfNew(
                    eventID: eventID,
                    subtitle: repoID,
                    body: "Default branch CI failed"
                )
            }
        }

        for run in new.myBranchRuns where run.status == .failure {
            let eventID = "ci-failure:\(repoID):\(run.id)"
            let wasFailure = old?.myBranchRuns.first { $0.id == run.id }?.status == .failure
            if !wasFailure {
                sendIfNew(
                    eventID: eventID,
                    subtitle: repoID,
                    body: "Branch '\(run.branch)' failed: \(run.workflowName)"
                )
            }
        }

        for pr in new.myPRs where pr.ciStatus == .failure {
            let eventID = "ci-failure:\(repoID):\(pr.id)"
            let wasFailure = old?.myPRs.first { $0.id == pr.id }?.ciStatus == .failure
            if !wasFailure {
                sendIfNew(
                    eventID: eventID,
                    subtitle: repoID,
                    body: "PR #\(pr.number) CI failed: \(pr.title)"
                )
            }
        }
    }

    private func checkReviewRequests(old: RepoStatus?, new: RepoStatus) {
        let repoID = new.config.id
        let oldIDs = Set(old?.reviewRequests.map(\.id) ?? [])

        for pr in new.reviewRequests where !oldIDs.contains(pr.id) {
            let eventID = "review-request:\(repoID):\(pr.number)"
            sendIfNew(
                eventID: eventID,
                subtitle: repoID,
                body: "Review requested on PR #\(pr.number): \(pr.title)"
            )
        }
    }

    private func sendIfNew(eventID: String, subtitle: String, body: String) {
        guard !notifiedEventIDs.contains(eventID) else { return }
        notifiedEventIDs.insert(eventID)

        let content = UNMutableNotificationContent()
        content.title = "Canary"
        content.subtitle = subtitle
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: eventID,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("[NotificationService] Failed to send notification: \(error)")
            }
        }
    }
}
