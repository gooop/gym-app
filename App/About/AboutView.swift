import SwiftUI

struct AboutView: View {
    let dismiss: () -> Void

    var body: some View {
        ScrollView { // the real text will be longer than the sheet
            Text("About placeholder.").frame(maxWidth: .infinity, alignment: .leading).padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: dismiss) { Text("Dismiss").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 36) }
                .buttonStyle(.glassProminent).tint(.orange)
                .padding(.horizontal, 24).padding(.bottom, 8)
        }
    }
}
