import SwiftUI

struct AboutView: View {
    let dismiss: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("About").font(.system(size: 34, weight: .bold)).tracking(-0.8).accessibilityAddTraits(.isHeader)
                Text("Thank you for downloading Gain Time!")
                Text("Feedback or bug reports are welcome at [gooopbrand@gmail.com](mailto:gooopbrand@gmail.com)")
                Text("Support the development, and see the roadmap at [gooop.github.io/gym-app](https://gooop.github.io/gym-app/) or donate directly on [ko-fi](https://ko-fi.com/gooop).")
                Text("[Privacy policy](https://gooop.github.io/gym-app/privacy.html)")
                Text("Copyright 2027 Gooop Ltd.").subtitle()
            }
            .tint(.orange) // the links
            .frame(maxWidth: .infinity, alignment: .leading).padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: dismiss) { Text("Dismiss").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 36) }
                .buttonStyle(.glassProminent).tint(.orange)
                .padding(.horizontal, 24).padding(.bottom, 8)
        }
    }
}
