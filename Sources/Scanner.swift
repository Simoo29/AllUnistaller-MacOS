import Foundation

enum Scanner {
    static let fm = FileManager.default
    static var home: URL { fm.homeDirectoryForCurrentUser }

    static func installedApps() -> [AppInfo] {
        var found: [AppInfo] = []
        func walk(_ dir: URL, depth: Int) {
            let children = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey],
                                                       options: [.skipsHiddenFiles])) ?? []
            for url in children {
                if url.pathExtension == "app" {
                    guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier,
                          !id.hasPrefix("com.apple."), id != Bundle.main.bundleIdentifier else { continue }
                    let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
                    found.append(AppInfo(url: url, name: url.deletingPathExtension().lastPathComponent,
                                         bundleID: id, version: version))
                } else if depth > 0, (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true {
                    walk(url, depth: depth - 1)
                }
            }
        }
        walk(URL(fileURLWithPath: "/Applications"), depth: 2)
        walk(home.appendingPathComponent("Applications"), depth: 2)
        return found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static let places: [(String, Kind)] = [
        ("Caches", .cache), ("HTTPStorages", .data), ("Application Support", .data),
        ("Preferences", .data), ("Preferences/ByHost", .data), ("Containers", .data),
        ("Group Containers", .data), ("Saved Application State", .data), ("WebKit", .data),
        ("Cookies", .data), ("Logs", .cache), ("Application Scripts", .component),
        ("LaunchAgents", .component), ("LaunchDaemons", .component),
        ("PrivilegedHelperTools", .component), ("Internet Plug-Ins", .component),
        ("PreferencePanes", .component), ("QuickLook", .component), ("Services", .component)
    ]

    static func matches(_ name: String, _ id: String) -> Bool {
        name == id || name.hasPrefix(id + ".")
    }

    static func scan(_ app: AppInfo, allApps: [AppInfo]) -> [Item] {
        let id = app.bundleID.lowercased()
        let appName = app.name.lowercased()
        let others = allApps.map { $0.bundleID.lowercased() }.filter { $0 != id && $0.hasPrefix(id + ".") }
        let nameIsShared = allApps.filter { $0.name.lowercased() == appName }.count > 1

        var items = [Item(url: app.url, kind: .app, size: size(app.url), certain: true, note: "n_app")]
        let roots = [home.appendingPathComponent("Library"), URL(fileURLWithPath: "/Library")]

        for root in roots {
            for (folder, kind) in places {
                let dir = root.appendingPathComponent(folder)
                let children = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
                for url in children {
                    let n = url.lastPathComponent.lowercased()
                    if others.contains(where: { matches(n, $0) }) { continue }

                    var certain = false
                    var note = ""
                    if folder == "Group Containers" {
                        guard n.hasSuffix("." + id) || n.contains("." + id + ".") else { continue }
                        note = "n_shared"
                    } else if matches(n, id) {
                        certain = true
                        note = "n_id"
                    } else if folder.hasPrefix("Launch"), launches(url, app: app) {
                        certain = true
                        note = "n_launch"
                    } else if n == appName, appName.count >= 3, !nameIsShared {
                        note = "n_name"
                    } else {
                        continue
                    }

                    if folder == "Containers", hasDocuments(url) {
                        certain = false
                        note = "n_docs"
                    }
                    items.append(Item(url: url, kind: kind, size: size(url), certain: certain, note: note))
                }
            }
        }
        return items
    }

    static func launches(_ plist: URL, app: AppInfo) -> Bool {
        guard let dict = NSDictionary(contentsOf: plist) else { return false }
        var paths = dict["ProgramArguments"] as? [String] ?? []
        if let program = dict["Program"] as? String { paths.append(program) }
        return paths.contains { $0.hasPrefix(app.url.path + "/") }
    }

    static func hasDocuments(_ container: URL) -> Bool {
        let docs = container.appendingPathComponent("Data/Documents")
        let files = (try? fm.contentsOfDirectory(atPath: docs.path)) ?? []
        return files.contains { !$0.hasPrefix(".") }
    }

    static func size(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        func one(_ u: URL) -> Int64 {
            guard let v = try? u.resourceValues(forKeys: keys), v.isRegularFile == true else { return 0 }
            return Int64(v.totalFileAllocatedSize ?? 0)
        }
        var total = one(url)
        if let e = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys)) {
            for case let child as URL in e { total += one(child) }
        }
        return total
    }
}
