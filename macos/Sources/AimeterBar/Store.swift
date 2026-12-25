import AimeterCore
import Foundation

@MainActor
final class Store: ObservableObject {
    @Published private(set) var panels: [Panel] = []
    @Published private(set) var updated: Date?
    @Published private(set) var loading = false
    @Published private(set) var error: String?

    /// Same cadence as the TUI.
    private static let interval: Duration = .seconds(90)

    init() {
        Task {
            while true {
                await refresh()
                try? await Task.sleep(for: Self.interval)
            }
        }
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            panels = try await CLI.fetch()
            updated = Date()
            error = nil
        } catch {
            // Keep the last good panels on screen next to the error.
            self.error = error.localizedDescription
        }
    }
}
