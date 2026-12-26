import AimeterCore
import ServiceManagement
import SwiftUI

struct DashboardView: View {
    @ObservedObject var store: Store
    @State private var contentHeight: CGFloat = 200

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if store.panels.isEmpty {
                placeholder
            } else {
                panelList
            }
            Divider()
            footer
        }
        .frame(width: 400)
    }

    private var header: some View {
        HStack {
            Image(systemName: "bolt.fill").foregroundStyle(.pink)
            Text("aimeter").font(.headline)
            Spacer()
            if store.loading {
                ProgressView().controlSize(.small)
            }
            Button { Task { await store.refresh() } } label: {
                Image(systemName: "arrow.clockwise")
            }
            .keyboardShortcut("r", modifiers: [])
            .disabled(store.loading)
            .help("Refresh (R)")
            .accessibilityLabel("Refresh")
            OptionsMenu()
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var placeholder: some View {
        Text(store.updated == nil ? "Loading…" : "No services configured. Open Settings in the gear menu.")
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(30)
    }

    private var panelList: some View {
        // Keeps countdowns moving between refreshes.
        TimelineView(.periodic(from: .now, by: 30)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(store.panels.enumerated()), id: \.offset) { index, panel in
                        if index > 0 { Divider().padding(.horizontal, 14) }
                        PanelView(panel: panel, now: context.date)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                    }
                }
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: HeightKey.self, value: proxy.size.height)
                })
            }
            .onPreferenceChange(HeightKey.self) { contentHeight = $0 }
        }
        // A ScrollView has no natural height, so size it to its content and
        // only scroll once the screen runs out.
        .frame(height: min(contentHeight, maxHeight))
    }

    private var maxHeight: CGFloat {
        (NSScreen.main?.visibleFrame.height ?? 800) - 120
    }

    private var footer: some View {
        HStack {
            if let error = store.error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .lineLimit(2)
            }
            Spacer()
            if let updated = store.updated {
                Text("updated \(updated.formatted(date: .omitted, time: .standard))")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

private struct HeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct OptionsMenu: View {
    @Environment(\.openWindow) private var openWindow
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Menu {
            Button("Settings…") {
                openWindow(id: "settings")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut(",", modifiers: .command)
            Button("Open terminal dashboard") { openInTerminal("") }
            Divider()
            Toggle("Launch at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
            Divider()
            Button("Quit aimeter") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "gearshape")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Options")
    }

    private func openInTerminal(_ arguments: String) {
        do {
            NSWorkspace.shared.open(try CLI.terminalScript(arguments: arguments))
        } catch {
            NSLog("aimeter: open terminal: %@", error.localizedDescription)
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("aimeter: launch at login: %@", error.localizedDescription)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
