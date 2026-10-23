import SwiftUI
import WidgetKit

struct RunnerHomeView: View {
    @State private var referenceDate = RunnerTiming.referenceDate(for: .now)
    @State private var requestedReload = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Longroad Run").font(.largeTitle.bold())
                    Text("Layered 2D · Home Screen animation")
                        .foregroundStyle(.secondary)
                }
                RunnerAnimation(referenceDate: referenceDate, edge: 300)
                    .clipShape(.rect(cornerRadius: 28))
                    .frame(maxWidth: .infinity)
                Text("30 poses · 30 FPS target · one-second loop")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Add the widget").font(.title2.bold())
                    Text("1. Return to the Home Screen.")
                    Text("2. Touch and hold an empty area, then choose Edit → Add Widget.")
                    Text("3. Search for Longroad Run and add Running Person.")
                    Text("4. Keep the default full-color appearance for this test.")
                }
                Button(requestedReload ? "Reload requested" : "Reload widget", systemImage: "arrow.clockwise", action: reloadWidget)
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.62, green: 0.25, blue: 0.30))
                Text("This preview uses the same timer/font engine as the widget. Actual Home Screen frame rate is controlled by iOS and needs device testing. Reduce Motion displays a still frame.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .background(Color(red: 0.96, green: 0.95, blue: 0.93))
        .onAppear(perform: refreshInitialWidget)
    }

    private func reloadWidget() {
        referenceDate = RunnerTiming.referenceDate(for: .now)
        WidgetCenter.shared.reloadTimelines(ofKind: RunnerTiming.widgetKind)
        requestedReload = true
    }

    private func refreshInitialWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: RunnerTiming.widgetKind)
    }
}

#Preview {
    RunnerHomeView()
}
