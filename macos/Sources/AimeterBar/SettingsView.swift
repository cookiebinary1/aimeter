import AimeterCore
import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: Store
    @State private var services: [ServiceItem] = []
    @State private var sources: [String: String] = [:]
    @State private var loading = true
    @State private var notice: String?
    @State private var noticeIsError = false
    @State private var editingKeyProvider: ProviderInfo?
    @State private var keyDraft = ""
    @State private var editingCostService: ServiceItem?
    @State private var costDraft = ""

    private let credsStore = CredentialsStore()

    var body: some View {
        VStack(spacing: 0) {
            TabView {
                servicesTab
                    .tabItem { Label("Services", systemImage: "list.bullet") }
                credentialsTab
                    .tabItem { Label("Credentials", systemImage: "key") }
            }
            .padding(.top, 8)

            Divider()

            HStack {
                if let notice {
                    Text(notice)
                        .font(.caption)
                        .foregroundStyle(noticeIsError ? Color.red : Color.secondary)
                        .lineLimit(1)
                } else {
                    Text(credsStore.url.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Button("Reveal config") {
                    if FileManager.default.fileExists(atPath: credsStore.url.path) {
                        NSWorkspace.shared.activateFileViewerSelecting([credsStore.url])
                    } else {
                        NSWorkspace.shared.open(credsStore.url.deletingLastPathComponent())
                    }
                }
                .controlSize(.small)
                Button("Refresh") {
                    Task {
                        await reload()
                        await store.refresh()
                    }
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(width: 540, height: 460)
        .task { await reload() }
        .sheet(item: $editingKeyProvider) { provider in
            KeyEditorSheet(
                provider: provider,
                draft: $keyDraft,
                onSave: { saveSecret(for: provider, value: keyDraft) },
                onCancel: { editingKeyProvider = nil }
            )
        }
        .sheet(item: $editingCostService) { service in
            CostEditorSheet(
                service: service,
                draft: $costDraft,
                onSave: { saveCost(for: service, value: costDraft) },
                onCancel: { editingCostService = nil }
            )
        }
    }

    private var servicesTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Choose which services appear in the menu bar and set their order. Changes save automatically.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 4)

            if loading && services.isEmpty {
                Spacer()
                HStack {
                    Spacer()
                    ProgressView("Loading services…")
                    Spacer()
                }
                Spacer()
            } else {
                List {
                    ForEach(Array(services.enumerated()), id: \.element.id) { index, service in
                        HStack(spacing: 10) {
                            Toggle("", isOn: Binding(
                                get: { !service.hidden },
                                set: { visible in
                                    services[index].hidden = !visible
                                    persistLayout(message: visible ? "Shown \(service.name)" : "Hidden \(service.name)")
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(service.name)
                                        .fontWeight(.medium)
                                        .foregroundStyle(service.hidden ? .secondary : .primary)
                                    if service.custom {
                                        Text("custom")
                                            .font(.caption2)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(.quaternary, in: Capsule())
                                    }
                                }
                                Text(service.isConfigured ? service.source : "not configured")
                                    .font(.caption)
                                    .foregroundStyle(service.isConfigured ? Color.secondary : Color.orange)
                            }

                            Spacer()

                            Button(service.cost.isEmpty ? "Set cost" : service.cost) {
                                costDraft = service.cost
                                editingCostService = service
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help("Set monthly payment label (e.g. $20/mo)")

                            HStack(spacing: 2) {
                                Button {
                                    moveService(from: index, offset: -1)
                                } label: {
                                    Image(systemName: "chevron.up")
                                }
                                .disabled(index == 0)
                                .help("Move up")

                                Button {
                                    moveService(from: index, offset: 1)
                                } label: {
                                    Image(systemName: "chevron.down")
                                }
                                .disabled(index == services.count - 1)
                                .help("Move down")
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private var credentialsTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Keys saved here are stored in ~/.config/aimeter/credentials.json with 0600 permissions. Existing secrets are never displayed.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 4)

            List {
                ForEach(builtInProviders) { provider in
                    let source = sources[provider.id] ?? "missing"
                    let isEnv = source == "env"
                    let hasConfig = credsStore.hasConfigSecret(providerID: provider.id)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(provider.name)
                                .fontWeight(.medium)
                            HStack(spacing: 6) {
                                Text(source)
                                    .font(.caption)
                                    .foregroundStyle(source == "missing" ? Color.orange : Color.secondary)
                                if isEnv {
                                    Text("(set via env var)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        Spacer()

                        if hasConfig {
                            Button("Remove", role: .destructive) {
                                saveSecret(for: provider, value: "")
                            }
                            .controlSize(.small)
                        }

                        Button(hasConfig ? "Update" : "Set key") {
                            keyDraft = ""
                            editingKeyProvider = provider
                        }
                        .controlSize(.small)
                        .disabled(isEnv)
                        .help(isEnv ? "Shadowed by environment variable" : "Save key in credentials.json")
                    }
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.inset)
        }
    }

    private func reload() async {
        loading = true
        defer { loading = false }
        let fetchedSources = await CLI.fetchCredSources()
        sources = fetchedSources
        services = credsStore.loadServices(sources: fetchedSources)
    }

    private func moveService(from index: Int, offset: Int) {
        let target = index + offset
        guard services.indices.contains(index), services.indices.contains(target) else { return }
        services.swapAt(index, target)
        persistLayout(message: "Updated service order")
    }

    private func persistLayout(message: String) {
        let order = services.map(\.id)
        let hidden = services.filter(\.hidden).map(\.id)
        do {
            try credsStore.saveDashboard(order: order, hidden: hidden)
            setNotice(message, isError: false)
            Task { await store.refresh() }
        } catch {
            setNotice("Save failed: \(error.localizedDescription)", isError: true)
        }
    }

    private func saveSecret(for provider: ProviderInfo, value: String) {
        editingKeyProvider = nil
        do {
            try credsStore.saveSecret(providerID: provider.id, value: value)
            let action = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Removed key for \(provider.name)"
                : "Saved key for \(provider.name)"
            setNotice(action, isError: false)
            Task {
                await reload()
                await store.refresh()
            }
        } catch {
            setNotice("Save failed: \(error.localizedDescription)", isError: true)
        }
    }

    private func saveCost(for service: ServiceItem, value: String) {
        editingCostService = nil
        do {
            try credsStore.saveCost(providerID: service.id, value: value)
            setNotice("Updated cost for \(service.name)", isError: false)
            Task {
                await reload()
                await store.refresh()
            }
        } catch {
            setNotice("Save failed: \(error.localizedDescription)", isError: true)
        }
    }

    private func setNotice(_ text: String, isError: Bool) {
        notice = text
        noticeIsError = isError
    }
}

private struct KeyEditorSheet: View {
    let provider: ProviderInfo
    @Binding var draft: String
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Set \(provider.isOAuth ? "access token" : "API key") for \(provider.name)")
                .font(.headline)
            SecureField("Paste key here", text: $draft)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        onSave()
                    }
                }
            Text("Stored locally in ~/.config/aimeter/credentials.json (0600).")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel)
                Button("Save", action: onSave)
                    .keyboardShortcut(.defaultAction)
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}

private struct CostEditorSheet: View {
    let service: ServiceItem
    @Binding var draft: String
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Monthly cost label for \(service.name)")
                .font(.headline)
            TextField("e.g. $20/mo, €18/mo (leave empty to clear)", text: $draft)
                .textFieldStyle(.roundedBorder)
                .onSubmit(onSave)
            Text("Shown in the panel header. Leave empty to use the default or hide.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel)
                Button("Save", action: onSave)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}
