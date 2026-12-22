import SwiftUI

struct FactoryView: View {
    @ObservedObject var store: FactoryStore
    @State private var showParked = false
    @State private var galleryUnavailable = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let feed = store.feed {
                        content(feed)
                    } else if store.failed {
                        Label("Configuration Factory illisible", systemImage: "exclamationmark.triangle")
                    } else {
                        ProgressView("Lecture de la file…").frame(maxWidth: .infinity)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack(spacing: 12) {
                if let feed = store.feed {
                    Text("Actualisé à \(feed.updated, style: .time)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if store.refreshing {
                    ProgressView().controlSize(.small)
                } else {
                    Button("Actualiser", systemImage: "arrow.clockwise") { store.refresh() }
                        .keyboardShortcut("r")
                }
                Button("Quitter Canary", systemImage: "power") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .padding(.horizontal, 16)
            .frame(height: 38)
        }
        .alert("Captures introuvables ou modifiées", isPresented: $galleryUnavailable) {
            Button("OK") {}
        }
    }

    @ViewBuilder
    private func content(_ feed: FactoryFocus) -> some View {
        if feed.unavailable > 0 {
            Label("Vue partielle · données indisponibles", systemImage: "exclamationmark.triangle")
                .font(.callout).foregroundStyle(.secondary)
        }
        if feed.decisions.isEmpty {
            Label(feed.unavailable == 0 ? "Aucune décision en attente" : "Aucune décision confirmée",
                  systemImage: feed.unavailable == 0 ? "checkmark.circle" : "questionmark.circle")
                .font(.headline)
        } else {
            ForEach(feed.decisions) { item in
                decision(item, first: item.id == feed.decisions.first?.id)
            }
        }
        if !feed.activity.isEmpty {
            group("En autonomie", items: feed.activity, symbol: "gearshape.2")
        }
        if !feed.delivered.isEmpty {
            group("Livraisons vérifiées", items: feed.delivered, symbol: "checkmark.circle.fill")
        }
        if !feed.parked.isEmpty {
            DisclosureGroup(isExpanded: $showParked) {
                ForEach(feed.parked) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.project).font(.caption).foregroundStyle(.secondary)
                        Text(item.title).font(.callout.weight(.medium))
                        if let question = item.question { Text(question).font(.caption).foregroundStyle(.secondary) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                }
            } label: {
                Text("En pause · \(feed.parked.count)").font(.callout.weight(.medium))
            }
        }
        if let scan = feed.triage {
            let recent = scan.isRecent(at: Date())
            let complete = recent && scan.unconfirmed_checks == 0 && scan.state == "idle"
            HStack {
                Label("\(scan.repositories.count) dépôts · \(scan.checked_prs) PR", systemImage: "antenna.radiowaves.left.and.right")
                Spacer()
                Text(!recent ? "Scan ancien" : complete ? "CI et revues OK" : scan.state == "blocker_found" ? "Blocage CI / revue" : "Scan partiel")
            }.foregroundStyle(.secondary).font(.caption)
        }
    }

    private func decision(_ item: FocusItem, first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Image(systemName: "diamond.fill").foregroundStyle(.orange)
                Text(first ? "Ta priorité" : "À décider").fontWeight(.semibold)
                Spacer()
                Text(item.project)
                if let link = item.link { Text("#" + link.lastPathComponent).monospacedDigit() }
            }
            .font(.callout)
            Text(item.title).font(first ? .title2.bold() : .headline)
            if let question = item.question {
                Text(question).foregroundStyle(.secondary)
            } else {
                Text(item.task.state == "awaiting_evidence_decision" ? "Départager les preuves" : "Décision attendue")
            }
            HStack {
                if item.gallery?.gallery != nil {
                    Button("Voir les captures", systemImage: "photo.on.rectangle") {
                        guard let file = item.galleryURL(), NSWorkspace.shared.open(file) else {
                            galleryUnavailable = true
                            return
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                if let link = item.link {
                    Link(destination: link) {
                        Label("Voir la PR", systemImage: "arrow.up.right")
                    }
                }
                Spacer()
                Text(String((item.task.revision ?? item.id).prefix(8)))
                    .font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
            }.padding(.top, 3)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(14)
        .background(.background.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary))
    }

    private func group(_ name: String, items: [FocusItem], symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(items) { item in
                HStack(spacing: 9) {
                    Image(systemName: symbol).foregroundStyle(item.task.state == "ready" ? Color.green : Color.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.project).font(.callout.bold())
                        Text(item.title).font(.callout).foregroundStyle(.secondary).lineLimit(2).help(item.title)
                    }
                    Spacer()
                    if let link = item.link {
                        Link("#" + link.lastPathComponent, destination: link).font(.callout.monospacedDigit())
                    } else if item.task.state == "queued" {
                        Text("En file").font(.caption)
                    }
                }
            }
        }
    }
}
