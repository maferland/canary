import AppKit
import Foundation
import SwiftUI

enum ScreenshotGenerator {
    static func runIfRequested() {
        guard CommandLine.arguments.contains("--screenshot") else { return }
        Task { @MainActor in
            await captureAndSave()
            exit(0)
        }
    }

    @MainActor
    private static func captureAndSave() async {
        let sampleConfig = RepoConfig(owner: "apple", name: "swift")
        var sampleStatus = RepoStatus(config: sampleConfig)
        sampleStatus.defaultBranchCI = .success
        sampleStatus.myPRs = [
            PullRequestInfo(
                id: 1,
                number: 42,
                title: "Add async/await support",
                url: URL(string: "https://github.com/apple/swift/pull/42")!,
                ciStatus: .success,
                reviewState: .none,
                updatedAt: Date()
            )
        ]

        let view = ScreenshotPreviewView(statuses: [sampleStatus])
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0

        guard let image = renderer.nsImage else {
            print("Screenshot: failed to render image")
            return
        }

        let outputPath = CommandLine.arguments
            .drop(while: { $0 != "--screenshot-output" })
            .dropFirst()
            .first ?? "screenshot.png"

        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:])
        else {
            print("Screenshot: failed to encode PNG")
            return
        }

        let url = URL(fileURLWithPath: outputPath)
        try? png.write(to: url)
        print("Screenshot saved to \(url.path)")
    }
}

private struct ScreenshotPreviewView: View {
    let statuses: [RepoStatus]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(statuses) { status in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Image(systemName: "bird")
                            .foregroundStyle(Color.accentColor)
                        Text("\(status.config.owner)/\(status.config.name)")
                            .font(.headline)
                        Spacer()
                        CIStatusBadge(status: status.defaultBranchCI)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    if !status.myPRs.isEmpty {
                        Text("My PRs")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)

                        ForEach(status.myPRs) { pr in
                            HStack {
                                Image(systemName: "arrow.triangle.pull")
                                    .foregroundStyle(.secondary)
                                Text(pr.title)
                                    .lineLimit(1)
                                Spacer()
                                CIStatusBadge(status: pr.ciStatus)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .frame(width: 320)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct CIStatusBadge: View {
    let status: CIStatus

    var body: some View {
        Image(systemName: iconName)
            .foregroundStyle(color)
    }

    private var iconName: String {
        switch status {
        case .success: return "checkmark.circle.fill"
        case .failure: return "xmark.circle.fill"
        case .pending: return "clock.fill"
        case .unknown: return "circle.dashed"
        }
    }

    private var color: Color {
        switch status {
        case .success: return .green
        case .failure: return .red
        case .pending: return .orange
        case .unknown: return .secondary
        }
    }
}
