import SwiftUI
import ServiceManagement

@main @MainActor
struct QuitKit {
    static func main() {
        let app = NSApplication.shared
        if let identifier = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
            .contains(where: { $0 != .current && !$0.isTerminated && $0.isFinishedLaunching }) {
            return
        }
        let delegate = Delegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
    let model = Model()
    let panel = NSPopover()
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    func applicationDidFinishLaunching(_ notification: Notification) {
        let button = status.button!
        button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "QuitKit")
        button.toolTip = "QuitKit"
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.target = self
        button.action = #selector(toggle)
        panel.behavior = .transient
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now()+0.4) { self.show() }
        }
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(update), name: name, object: nil)
        }
    }
    @objc func update() { if panel.isShown { model.refresh() } }
    @objc func toggle() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            panel.close()
            let menu = NSMenu()
            let quit = menu.addItem(withTitle: "Quit QuitKit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            quit.target = NSApp
            quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
            if let button = status.button {
                menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.isFlipped ? button.bounds.maxY : button.bounds.minY), in: button)
            }
        } else if panel.isShown {
            panel.performClose(nil)
        } else { show() }
    }
    func show() {
        guard let button = status.button else { return }
        model.refresh(reset: true)
        let available = button.window?.screen?.visibleFrame.height ?? NSScreen.main?.visibleFrame.height ?? 700
        let rows = max(2, min(model.entries.count, 11, Int((available - 180)/40)))
        let size = NSSize(width: 336, height: 140 + rows * 40)
        let host = NSHostingController(rootView: Panel(model: model, run: run))
        host.sizingOptions = []
        host.view.setFrameSize(size)
        host.preferredContentSize = size
        panel.contentViewController = host
        panel.contentSize = size
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        host.view.window?.makeKey()
    }
    func run(_ force: Bool) {
        let items = model.targets
        guard !items.isEmpty else { return }
        panel.close()
        if force {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Force quit \(items.count == 1 ? items[0].name : "\(items.count) apps")?"
            alert.informativeText = "Unsaved changes may be lost.\n\n" + items.map(\.name).joined(separator: ", ")
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Force Quit").hasDestructiveAction = true
            NSApp.activate()
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        }
        let failed = model.quit(items, force: force)
        if !failed.isEmpty {
            let alert = NSAlert()
            alert.messageText = "Couldn’t send a quit request"
            alert.informativeText = failed.joined(separator: ", ")
            NSApp.activate()
            alert.runModal()
        }
    }
}

struct Panel: View {
    @ObservedObject var model: Model
    let run: (Bool) -> Void
    @State private var hovered: pid_t?
    @State private var login = SMAppService.mainApp.status
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("QuitKit").font(.system(size: 17, weight: .bold, design: .rounded))
                    Text("\(model.selected.count) of \(model.entries.count) selected")
                        .font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                let all = model.selected.count == model.entries.count
                Button(all ? "Clear All" : "Select All") { model.choose(model.entries, !all) }
                    .buttonStyle(.bordered).buttonBorderShape(.capsule).disabled(model.entries.isEmpty)
                Menu {
                    Toggle("Launch at Login", isOn: Binding(get: { login == .enabled }, set: changeLogin))
                    if login == .requiresApproval {
                        Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    }
                    Divider()
                    Button("Force Quit Selected…", role: .destructive) { run(true) }.disabled(model.selected.isEmpty)
                    Divider()
                    Button("Quit QuitKit") { NSApp.terminate(nil) }
                } label: { Image(systemName: "gearshape").font(.title3) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Settings and force quit")
            }.padding(.horizontal, 18).frame(height: 66)
            Divider()
            ScrollView {
                VStack(spacing: 0) {
                    if model.entries.isEmpty { Text("No running apps to quit").foregroundStyle(.secondary).padding() }
                    ForEach(model.entries) { item in
                        let checked = model.selected.contains(item.id)
                        Button { model.choose([item], !checked) } label: {
                            HStack(spacing: 11) {
                                if let icon = item.app.icon {
                                    Image(nsImage: icon).resizable().frame(width: 29, height: 29)
                                }
                                Text(item.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                Spacer(minLength: 4)
                                if !checked {
                                    Text("Keep open").font(.caption).foregroundStyle(.secondary)
                                }
                                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(checked ? Color.accentColor : Color.secondary.opacity(0.5))
                            }.padding(.horizontal, 10).frame(height: 40)
                            .background(hovered == item.id ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        .accessibilityLabel(item.name).accessibilityValue(checked ? "Selected to quit" : "Keep open")
                        .onHover { hovered = $0 ? item.id : nil }
                        .help(item.app.bundleURL?.path ?? item.name)
                    }
                }.padding(.horizontal, 8).padding(.vertical, 6)
            }.scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
            Divider()
            if !model.message.isEmpty { Text(model.message).font(.caption).lineLimit(2).padding(6) }
            Button { run(false) } label: {
                Text(model.selected.isEmpty ? "Quit Selected" : "Quit \(model.selected.count) \(model.selected.count == 1 ? "App" : "Apps")")
                    .font(.system(size: 14, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 21)
            }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
            .disabled(model.selected.isEmpty).padding(.horizontal, 14).frame(height: 60)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { login = SMAppService.mainApp.status }
    }
    func changeLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled { try service.register() } else { try service.unregister() }
            model.message = service.status == .requiresApproval ? "Allow QuitKit in System Settings → Login Items." : ""
        } catch { model.message = error.localizedDescription }
        login = service.status
    }
}
