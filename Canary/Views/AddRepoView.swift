import SwiftUI

struct AddRepoView: View {
    @EnvironmentObject var configStore: ConfigStore
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [GitHubRepo] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search repositories", text: $query)
                .textFieldStyle(.roundedBorder)
                .padding()
                .onChange(of: query) { _, newValue in
                    scheduleSearch(newValue)
                }

            if isSearching {
                ProgressView()
                    .padding()
                Spacer()
            } else if results.isEmpty && !query.isEmpty {
                Text("No results")
                    .foregroundStyle(.secondary)
                    .padding()
                Spacer()
            } else {
                List(results, id: \.fullName) { repo in
                    Button {
                        configStore.addRepo(owner: repo.owner.login, name: repo.name)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(repo.fullName)
                                .bold()
                            if let desc = repo.description {
                                Text(desc)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: 380, height: 400)
    }

    private func scheduleSearch(_ query: String) {
        searchTask?.cancel()
        guard !query.isEmpty else {
            results = []
            return
        }
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            isSearching = true
            do {
                let repos = try await GitHubService.searchRepositories(query: query)
                guard !Task.isCancelled else { return }
                results = repos
            } catch {
                results = []
            }
            isSearching = false
        }
    }
}
