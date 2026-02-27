import SwiftUI

struct MenuBarLabel: View {
    let issueCount: Int

    var body: some View {
        if issueCount > 0 {
            Label("\(issueCount)", systemImage: "bird.fill")
        } else {
            Image(systemName: "bird.fill")
        }
    }
}
