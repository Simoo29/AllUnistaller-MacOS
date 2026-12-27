import SwiftUI
import AppKit

enum Page: Hashable {
    case home, history, settings
    case app(AppInfo)
}

@MainActor
final class Store: ObservableObject {
    @Published var apps: [AppInfo] = []
    @Published var page: Page? = .home { didSet { if page != oldValue { pageChanged() } } }
    @Published var query = ""
    @Published var items: [Item] = []
    @Published var selected: Set<String> = []
    @Published var busy = false
    @Published var pending: Action?
    @Published var message: String?
    @Published var history: [LogEntry] = []
    @Published var diskAccess = false
    @Published var refreshing = false
    @Published var lastCheck: Date?
    @Published var showInfo = false

    init() {
        Theme.apply(UserDefaults.standard.string(forKey: "theme") ?? "system")
        if let data = UserDefaults.standard.data(forKey: "history"),
           let saved = try? JSONDecoder().decode([LogEntry].self, from: data) { history = saved }
        checkDiskAccess()
        reload()
    }

    var filtered: [AppInfo] {
        query.isEmpty ? apps : apps.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    func reload() {
        Task {
            apps = await Task.detached { Scanner.installedApps() }.value
        }
    }

    func checkDiskAccess() {
        let home = Scanner.home.path
        let files = [home + "/Library/Application Support/com.apple.TCC/TCC.db",
                     "/Library/Application Support/com.apple.TCC/TCC.db"]
        let folders = [home + "/Library/Safari", home + "/Library/Mail",
                       home + "/Library/Application Support/com.apple.TCC"]
        let canOpen = files.contains { path in
            guard let handle = FileHandle(forReadingAtPath: path) else { return false }
            try? handle.close()
            return true
        }
        diskAccess = canOpen || folders.contains {
            (try? FileManager.default.contentsOfDirectory(atPath: $0)) != nil
        }
    }

    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        Task {
            async let found = Task.detached { Scanner.installedApps() }.value
            try? await Task.sleep(nanoseconds: 900_000_000)
            apps = await found
            checkDiskAccess()
            lastCheck = Date()
            refreshing = false
        }
    }

    private func pageChanged() {
        items = []; selected = []; message = nil; pending = nil; showInfo = false
        if case .app(let app) = page { scan(app) }
    }

    func scan(_ app: AppInfo) {
        busy = true
        let all = apps
        Task {
            let result = await Task.detached { Scanner.scan(app, allApps: all) }.value
            guard page == .app(app) else { return }
            items = result
            selected = Set(result.filter(\.certain).map(\.id))
            busy = false
        }
    }

    func targets(_ action: Action) -> [Item] {
        items.filter { action.includes($0.kind) && selected.contains($0.id) }
    }

    func perform(_ action: Action, on app: AppInfo) {
        if !NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).isEmpty {
            message = t("is_open", ["a": app.name])
            return
        }
        let permanent = UserDefaults.standard.bool(forKey: "permanent")
        let list = targets(action)
        let appItems = list.filter { $0.kind == .app }
        if !appItems.isEmpty, !Remover.remove(appItems.map(\.url), permanent: permanent).isEmpty {
            message = t("app_failed")
            return
        }
        let others = list.filter { $0.kind != .app }
        let failed = Set(Remover.remove(others.map(\.url), permanent: permanent).map(\.path))
        let done = appItems + others.filter { !failed.contains($0.url.path) }
        if !done.isEmpty {
            history.insert(LogEntry(date: Date(), app: app.name, action: action.rawValue, permanent: permanent,
                                    files: done.map(\.url.path), bytes: done.reduce(0) { $0 + $1.size }), at: 0)
            UserDefaults.standard.set(try? JSONEncoder().encode(history), forKey: "history")
        }
        let report = t(permanent ? "deleted" : "moved", ["n": "\(done.count)"])
            + (failed.isEmpty ? "" : "\n" + t("not_removed") + "\n" + failed.sorted().joined(separator: "\n"))
        let uninstalled = action == .uninstall && !appItems.isEmpty
        if uninstalled {
            items = []; selected = []
            reload()
        } else {
            items.removeAll { item in done.contains { $0.id == item.id } }
        }
        message = report
        if uninstalled && !permanent {
            DispatchQueue.main.async { self.remindTrash(app.name) }
        }
    }

    private func remindTrash(_ name: String) {
        if UserDefaults.standard.bool(forKey: "hideTrashReminder") { return }
        let alert = NSAlert()
        alert.messageText = t("trash_title", ["a": name])
        alert.informativeText = t("trash_text")
        alert.addButton(withTitle: t("ok"))
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = t("dont_show")
        alert.runModal()
        if alert.suppressionButton?.state == .on {
            UserDefaults.standard.set(true, forKey: "hideTrashReminder")
        }
    }

    func openDiskAccess() {
        let protected = Scanner.home.appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db")
        _ = try? Data(contentsOf: protected)
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}
