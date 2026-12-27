import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct AllUninstallerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var store = Store()

    init() {
        UserDefaults.standard.set([L.code], forKey: "AppleLanguages")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 850, minHeight: 540)
                .environment(\.layoutDirection, L.rtl ? .rightToLeft : .leftToRight)
                .environment(\.locale, L.locale)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    store.checkDiskAccess()
                }
        }
        .windowStyle(.hiddenTitleBar)
    }
}

func readable(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

struct ContentView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        NavigationSplitView {
            List(selection: $store.page) {
                Section {
                    Label(t("overview"), systemImage: "square.grid.2x2").tag(Page.home)
                    Label(t("history"), systemImage: "clock.arrow.circlepath").tag(Page.history)
                    Label(t("settings"), systemImage: "gearshape").tag(Page.settings)
                }
                Section("\(t("apps")) (\(store.filtered.count))") {
                    ForEach(store.filtered) { app in
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                                .resizable().frame(width: 22, height: 22)
                            Text(app.name).lineLimit(1)
                        }
                        .tag(Page.app(app))
                    }
                }
            }
            .searchable(text: $store.query, placement: .sidebar, prompt: Text(t("search")))
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
        } detail: {
            switch store.page {
            case .app(let app): DetailView(app: app)
            case .history: HistoryView()
            case .settings:
                if store.showInfo { InfoView() } else { SettingsView() }
            default: HomeView()
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable().frame(width: 110, height: 110)
            Text("AllUninstaller").font(.largeTitle.bold())
            Text(t("apps_found", ["n": "\(store.apps.count)"]))
            if store.diskAccess {
                Label(t("disk_ok"), systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .transition(.scale.combined(with: .opacity))
            } else {
                Text(t("disk_need"))
                    .foregroundStyle(.secondary)
                Button(t("disk_give")) { store.openDiskAccess() }
                Text(t("disk_hint"))
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Button { store.refresh() } label: {
                HStack(spacing: 6) {
                    if store.refreshing {
                        ProgressView().controlSize(.small)
                        Text(t("checking"))
                    } else {
                        Image(systemName: "arrow.clockwise")
                        Text(t("refresh"))
                    }
                }
                .frame(minWidth: 140, minHeight: 18)
            }
            .disabled(store.refreshing)
            if let date = store.lastCheck, !store.refreshing {
                Label(t("checked", ["t": date.formatted(.dateTime.hour().minute().second().locale(L.locale)), "n": "\(store.apps.count)"]),
                      systemImage: "checkmark")
                    .font(.caption).foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .animation(.spring(duration: 0.35), value: store.refreshing)
        .animation(.spring(duration: 0.35), value: store.diskAccess)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct DetailView: View {
    @EnvironmentObject var store: Store
    let app: AppInfo

    var total: Int64 { store.items.reduce(0) { $0 + $1.size } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                    .resizable().frame(width: 72, height: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text(app.name).font(.title.bold())
                    Text("\(t("version", ["v": app.version])) · \(app.bundleID)").foregroundStyle(.secondary)
                    Text(app.url.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                }
                Spacer()
                Text(readable(total)).font(.title2)
            }

            HStack {
                button(.cache, "sparkles")
                button(.data, "eraser")
                Spacer()
                button(.uninstall, "trash").buttonStyle(.borderedProminent).tint(.red)
            }

            if let message = store.message {
                ScrollView { Text(message).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                    .frame(maxHeight: 90)
            }

            if store.busy {
                ProgressView(t("searching")).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(store.items) { item in
                    Toggle(isOn: Binding(
                        get: { store.selected.contains(item.id) },
                        set: { on in
                            if on { store.selected.insert(item.id) } else { store.selected.remove(item.id) }
                        })) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.url.path).lineLimit(1).truncationMode(.middle).help(item.url.path)
                                Text("\(t(item.kind.rawValue)) · \(t(item.note))")
                                    .font(.caption)
                                    .foregroundStyle(item.certain ? Color.secondary : Color.orange)
                            }
                            Spacer()
                            Text(readable(item.size)).foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.checkbox)
                    .disabled(item.kind == .app)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .padding(24)
        .alert(store.pending?.question ?? "",
               isPresented: Binding(get: { store.pending != nil },
                                    set: { if !$0 { store.pending = nil } }),
               presenting: store.pending) { action in
            Button(t("cancel"), role: .cancel) {}
            Button(t("yes"), role: .destructive) { store.perform(action, on: app) }
        } message: { action in
            let list = store.targets(action)
            Text(t("items", ["n": "\(list.count)", "s": readable(list.reduce(0) { $0 + $1.size })]) + " " + t(UserDefaults.standard.bool(forKey: "permanent") ? "forever" : "to_trash"))
        }
    }

    private func button(_ action: Action, _ icon: String) -> some View {
        Button { store.pending = action } label: { Label(t(action.rawValue), systemImage: icon) }
            .controlSize(.large)
            .disabled(store.busy || store.targets(action).isEmpty)
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        if store.history.isEmpty {
            Text(t("no_history")).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List(store.history) { entry in
                DisclosureGroup {
                    ForEach(entry.files, id: \.self) { Text($0).font(.caption).textSelection(.enabled) }
                } label: {
                    Text("\(entry.app) · \(t(entry.action))\(entry.permanent ? " (\(t("permanent_tag")))" : "") · \(readable(entry.bytes)) · \(entry.date.formatted(.dateTime.day().month().year().hour().minute().locale(L.locale)))")
                }
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @AppStorage("theme") private var theme = "system"
    @AppStorage("permanent") private var permanent = false
    @AppStorage("hideTrashReminder") private var hideTrashReminder = false

    var body: some View {
        Form {
            Section(t("appearance")) {
                Picker(t("theme"), selection: $theme) {
                    Text(t("system")).tag("system")
                    Text(t("light")).tag("light")
                    Text(t("dark")).tag("dark")
                }
                .pickerStyle(.segmented)
                .onChange(of: theme) { _, value in Theme.apply(value) }
            }
            Section(t("uninstall_section")) {
                Toggle(t("perm_toggle"), isOn: $permanent)
                Text(t("perm_note"))
                    .font(.caption).foregroundStyle(.secondary)
                Toggle(t("remind"), isOn: Binding(
                    get: { !hideTrashReminder }, set: { hideTrashReminder = !$0 }))
            }
            Section(t("permissions")) {
                if store.diskAccess {
                    Label(t("disk_ok"), systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                } else {
                    Button(t("disk_give")) { store.openDiskAccess() }
                }
            }
            Section(t("info")) {
                Button { store.showInfo = true } label: { Label(t("app_info"), systemImage: "info.circle") }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }
}

enum Theme {
    static func apply(_ value: String) {
        let name: NSAppearance.Name? = value == "light" ? .aqua : value == "dark" ? .darkAqua : nil
        NSApplication.shared.appearance = name.flatMap { NSAppearance(named: $0) }
    }
}

struct InfoView: View {
    @EnvironmentObject var store: Store
    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"

    var body: some View {
        VStack(spacing: 28) {
            HStack(spacing: 22) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 140, height: 140)
                VStack(alignment: .leading, spacing: 6) {
                    Text("AllUninstaller").font(.system(size: 40, weight: .bold))
                    Text(t("version", ["v": version])).font(.title3).foregroundStyle(.secondary)
                }
            }
            Text("© Builder29. " + t("rights")).foregroundStyle(.secondary)
            Button {
                if let url = URL(string: "https://github.com/Simoo29/AllUnistaller-MacOS") {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Label(t("updates"), systemImage: "arrow.down.circle")
                    .frame(minWidth: 140, minHeight: 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topLeading) {
            Button { store.showInfo = false } label: { Label(t("settings"), systemImage: "chevron.backward") }
                .padding()
        }
    }
}
