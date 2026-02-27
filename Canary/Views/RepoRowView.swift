import SwiftUI

struct RepoRowView: View {
    let status: RepoStatus

    var body: some View {
        NavigationLink(value: status) {
            HStack {
                Circle()
                    .fill(worstStatusColor)
                    .frame(width: 8, height: 8)

                Text(status.config.id)
                    .bold()

                Spacer()

                Text(summaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var worstStatusColor: Color {
        let allStatuses = [status.defaultBranchCI]
            + status.myPRs.map(\.ciStatus)
            + status.myBranchRuns.map(\.status)
            + status.reviewRequests.map(\.ciStatus)

        if allStatuses.contains(.failure) { return .red }
        if allStatuses.contains(.pending) { return .yellow }
        if allStatuses.contains(.success) { return .green }
        return .gray
    }

    private var summaryText: String {
        var parts: [String] = []

        let failing = ([status.defaultBranchCI]
            + status.myPRs.map(\.ciStatus)
            + status.myBranchRuns.map(\.status))
            .filter { $0 == .failure }.count
        if failing > 0 { parts.append("\(failing) failing") }

        let reviewCount = status.reviewRequests.count
        if reviewCount > 0 { parts.append("\(reviewCount) review") }

        return parts.joined(separator: ", ")
    }
}
