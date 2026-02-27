import SwiftUI

struct RepoDetailView: View {
    let status: RepoStatus

    var body: some View {
        List {
            if status.config.watchMainCI {
                Section("Default Branch CI") {
                    defaultBranchRow
                }
            }

            if status.config.watchMyPRs, !status.myPRs.isEmpty {
                Section("My Pull Requests") {
                    ForEach(status.myPRs) { pr in
                        pullRequestRow(pr)
                    }
                }
            }

            if status.config.watchMyBranches, !status.myBranchRuns.isEmpty {
                Section("My Branches") {
                    ForEach(status.myBranchRuns) { run in
                        branchRunRow(run)
                    }
                }
            }

            if status.config.watchReviewRequests, !status.reviewRequests.isEmpty {
                Section("Review Requests") {
                    ForEach(status.reviewRequests) { pr in
                        pullRequestRow(pr)
                    }
                }
            }
        }
        .navigationTitle(status.config.id)
        .frame(width: 380)
    }

    private var defaultBranchRow: some View {
        Button {
            // no URL for default branch CI status row
        } label: {
            HStack {
                statusIcon(status.defaultBranchCI)
                Text("main")
                Spacer()
                Text(status.lastUpdated.relativeFormatted)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func pullRequestRow(_ pr: PullRequestInfo) -> some View {
        Button {
            NSWorkspace.shared.open(pr.url)
        } label: {
            HStack {
                statusIcon(pr.ciStatus)
                Text(pr.title)
                    .lineLimit(1)
                Spacer()
                Text(pr.updatedAt.relativeFormatted)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func branchRunRow(_ run: BranchRun) -> some View {
        Button {
            NSWorkspace.shared.open(run.url)
        } label: {
            HStack {
                statusIcon(run.status)
                VStack(alignment: .leading, spacing: 2) {
                    Text(run.branch)
                        .lineLimit(1)
                    Text(run.workflowName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(run.updatedAt.relativeFormatted)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func statusIcon(_ ciStatus: CIStatus) -> some View {
        switch ciStatus {
        case .success:
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failure:
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
        case .pending:
            Image(systemName: "clock.fill").foregroundStyle(.yellow)
        case .unknown:
            Image(systemName: "questionmark.circle.fill").foregroundStyle(.gray)
        }
    }
}

private extension Date {
    var relativeFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}
