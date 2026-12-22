import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject var oauthService: OAuthService
    @EnvironmentObject var configStore: ConfigStore
    @EnvironmentObject var pollingService: PollingService

    @ObservedObject var factory: FactoryStore
    @State private var github = false
    @State private var showSettings = false
    @State private var showAddRepo = false

    var body: some View {
        if factory.enabled {
            VStack(spacing: 0) {
                Picker("Source", selection: $github) {
                    Text("Factory").tag(false)
                    Text("GitHub").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 4)
                if github {
                    githubView.onAppear {
                        pollingService.notificationsEnabled = true
                        if oauthService.isAuthenticated { pollingService.start(configStore: configStore) }
                    }
                    .onDisappear {
                        pollingService.notificationsEnabled = false
                        pollingService.stop()
                    }
                } else {
                    FactoryView(store: factory)
                }
            }
            .frame(width: 380, height: 470)
            .background(Color(nsColor: .windowBackgroundColor))
            .onDisappear { github = false }
        } else {
            githubView
        }
    }

    private var githubView: some View {
        VStack(spacing: 0) {
            if !oauthService.isAuthenticated {
                OnboardingView()
            } else if configStore.repos.isEmpty {
                emptyState
            } else {
                repoList
            }

            if oauthService.isAuthenticated {
                Divider()
                footer
            }
        }
        .frame(width: 380)
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(oauthService)
                .environmentObject(configStore)
        }
        .sheet(isPresented: $showAddRepo) {
            AddRepoView()
                .environmentObject(configStore)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bird.fill")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text("No repos yet")
                .font(.headline)
            Text("Add a repo to start monitoring CI and PRs.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Add Repo") {
                showAddRepo = true
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
    }

    private var repoList: some View {
        NavigationStack {
            List(sortedStatuses) { status in
                NavigationLink(value: status) {
                    RepoRowView(status: status)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .navigationDestination(for: RepoStatus.self) { s in
                RepoDetailView(status: s)
            }
        }
        .frame(minHeight: 200, maxHeight: 400)
    }

    private var footer: some View {
        HStack {
            if let updated = pollingService.lastUpdated {
                Text("Updated \(updated.relativeFormatted)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                pollingService.refreshNow()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var sortedStatuses: [RepoStatus] {
        pollingService.repoStatuses.sorted { $0.issueCount > $1.issueCount }
    }
}

private extension Date {
    var relativeFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}
