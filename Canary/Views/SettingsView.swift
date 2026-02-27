import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var oauthService: OAuthService
    @EnvironmentObject var configStore: ConfigStore

    @State private var selectedRepo: RepoConfig?
    @State private var showAddRepo = false

    var body: some View {
        TabView {
            accountTab
                .tabItem { Label("Account", systemImage: "person.circle") }

            reposTab
                .tabItem { Label("Repos", systemImage: "list.bullet") }

            perRepoTab
                .tabItem { Label("Per-Repo", systemImage: "slider.horizontal.3") }

            generalTab
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 380, height: 400)
    }

    private var accountTab: some View {
        VStack(spacing: 16) {
            if let username = UserDefaults.standard.string(forKey: "github_username") {
                HStack {
                    Image(systemName: "person.fill")
                    Text(username)
                        .bold()
                }
            }

            Button("Sign Out", role: .destructive) {
                oauthService.signOut()
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var reposTab: some View {
        VStack {
            List {
                ForEach(configStore.repos) { repo in
                    Text(repo.id)
                }
                .onDelete { indexSet in
                    indexSet.forEach { i in
                        configStore.removeRepo(id: configStore.repos[i].id)
                    }
                }
            }

            Button("Add Repo") {
                showAddRepo = true
            }
            .padding(.bottom)
            .sheet(isPresented: $showAddRepo) {
                AddRepoView()
                    .environmentObject(configStore)
            }
        }
    }

    private var perRepoTab: some View {
        VStack {
            if configStore.repos.isEmpty {
                Text("No repos configured")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .top) {
                    List(configStore.repos, selection: $selectedRepo) { repo in
                        Text(repo.id)
                            .tag(repo)
                    }
                    .frame(width: 160)

                    if var repo = selectedRepo {
                        Form {
                            Section("Watch") {
                                Toggle("Main CI", isOn: Binding(
                                    get: { repo.watchMainCI },
                                    set: { repo.watchMainCI = $0; configStore.updateRepo(repo) }
                                ))
                                Toggle("My PRs", isOn: Binding(
                                    get: { repo.watchMyPRs },
                                    set: { repo.watchMyPRs = $0; configStore.updateRepo(repo) }
                                ))
                                Toggle("My Branches", isOn: Binding(
                                    get: { repo.watchMyBranches },
                                    set: { repo.watchMyBranches = $0; configStore.updateRepo(repo) }
                                ))
                                Toggle("Review Requests", isOn: Binding(
                                    get: { repo.watchReviewRequests },
                                    set: { repo.watchReviewRequests = $0; configStore.updateRepo(repo) }
                                ))
                            }
                            Section("Notify") {
                                Toggle("On Failure", isOn: Binding(
                                    get: { repo.notifyOnFailure },
                                    set: { repo.notifyOnFailure = $0; configStore.updateRepo(repo) }
                                ))
                                Toggle("On Review Request", isOn: Binding(
                                    get: { repo.notifyOnReviewRequest },
                                    set: { repo.notifyOnReviewRequest = $0; configStore.updateRepo(repo) }
                                ))
                            }
                        }
                        .formStyle(.grouped)
                        .frame(maxWidth: .infinity)
                    } else {
                        Text("Select a repo")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }

    private var generalTab: some View {
        Form {
            Picker("Poll Interval", selection: $configStore.pollInterval) {
                Text("1 min").tag(TimeInterval(60))
                Text("2 min").tag(TimeInterval(120))
                Text("5 min").tag(TimeInterval(300))
                Text("10 min").tag(TimeInterval(600))
                Text("15 min").tag(TimeInterval(900))
                Text("30 min").tag(TimeInterval(1800))
            }

            LaunchAtLoginToggle()
        }
        .formStyle(.grouped)
        .padding()
    }
}

private struct LaunchAtLoginToggle: View {
    @State private var isEnabled = SMAppService.mainApp.status == .enabled

    var body: some View {
        Toggle("Launch at Login", isOn: $isEnabled)
            .onChange(of: isEnabled) { _, newValue in
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                } catch {
                    isEnabled = !newValue
                }
            }
    }
}
