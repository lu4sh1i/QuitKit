import AppKit
import Combine

struct Entry: Identifiable {
    let app: NSRunningApplication
    var id: pid_t { app.processIdentifier }
    var name: String { app.localizedName ?? app.bundleURL?.deletingPathExtension().lastPathComponent ?? "App \(id)" }
    var key: String { app.bundleIdentifier ?? app.bundleURL?.path ?? name }
}

@MainActor final class Model: ObservableObject {
    @Published var entries: [Entry] = []
    @Published var selected = Set<pid_t>()
    @Published var message = ""
    let prefs: UserDefaults
    init(_ prefs: UserDefaults = .standard) { self.prefs = prefs }
    var targets: [Entry] { entries.filter { selected.contains($0.id) } }
    func refresh(reset: Bool = false) {
        let next = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isTerminated && $0 != NSRunningApplication.current &&
            $0.bundleIdentifier != "com.apple.finder"
        }.map(Entry.init).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if reset {
            let excluded = Set(prefs.stringArray(forKey: "excluded") ?? [])
            selected = Set(next.filter { !excluded.contains($0.key) }.map(\.id))
            message = ""
        } else {
            selected.formIntersection(next.filter { item in entries.contains { $0.app == item.app } }.map(\.id))
        }
        entries = next
    }
    func choose(_ items: [Entry], _ on: Bool) {
        var excluded = Set(prefs.stringArray(forKey: "excluded") ?? [])
        for item in items {
            if on { selected.insert(item.id); excluded.remove(item.key) }
            else { selected.remove(item.id); excluded.insert(item.key) }
        }
        prefs.set(Array(excluded), forKey: "excluded")
    }
    func quit(_ items: [Entry], force: Bool) -> [String] {
        var failed = [String]()
        for item in items where !item.app.isTerminated && entries.contains(where: { $0.app == item.app }) {
            if !(force ? item.app.forceTerminate() : item.app.terminate()) { failed.append(item.name) }
        }
        return failed
    }
}
