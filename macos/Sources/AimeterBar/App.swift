import AimeterCore
import SwiftUI

@main
struct AimeterBarApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        MenuBarExtra {
            DashboardView(store: store)
        } label: {
            Image(systemName: symbol)
                .accessibilityLabel("aimeter")
        }
        .menuBarExtraStyle(.window)
    }

    /// The needle follows the most used quota.
    private var symbol: String {
        let step: String
        switch highestUsage(store.panels) ?? 0 {
        case 90...: step = "100"
        case 75...: step = "67"
        case 50...: step = "50"
        case 20...: step = "33"
        default: step = "0"
        }
        return "gauge.with.dots.needle.\(step)percent"
    }
}
