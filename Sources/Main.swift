import AppKit
import SwiftUI
@MainActor final class Delegate:NSObject,NSApplicationDelegate, NSPopoverDelegate {
    let control=Control(), pop=NSPopover()
    private var outside: Any?
    private var local: Any?
    private func dismiss() {
        if pop.isShown { pop.performClose(nil) }
    }
    func applicationDidResignActive(_ notification:Notification) { dismiss() }
    var item:NSStatusItem!
    func applicationDidFinishLaunching(_ notification:Notification){
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        let button=item.button!
        button.image=NSImage(systemSymbolName:"sun.and.horizon.fill", accessibilityDescription:"Hi Bye")
        button.imagePosition = .imageLeading
        button.title=" Hi Bye"
        button.target=self;button.action = #selector(toggle)
        control.changed = { [weak self] in
            guard let s=self else{return}
            s.item.button?.toolTip = s.control.known ? (s.control.online ? "AnyDesk service running":"AnyDesk service stopped") : "Status unavailable"
        }
        pop.behavior = .transient
        let host = NSHostingController(rootView:Panel(model:control))
        host.sizingOptions = [.preferredContentSize]
        pop.contentViewController = host
        pop.animates = false
        Timer.scheduledTimer(withTimeInterval:8,repeats:true) { [weak self] _ in
            DispatchQueue.main.async { if let s=self, s.pop.isShown {s.control.run()} }
        }
        pop.delegate = self
        toggle()
    }
    func popoverDidClose(_ notification:Notification) {
        if let outside { NSEvent.removeMonitor(outside) }
        if let local { NSEvent.removeMonitor(local) }
        outside=nil
        local=nil
    }
    func popoverDidShow(_ notification:Notification) {
        alignBelowMenu()
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown,.rightMouseDown,.otherMouseDown]
        outside = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.dismiss()
        }
        local = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
            if let s=self, s.pop.isShown, event.window !== s.pop.contentViewController?.view.window,
               event.window !== s.item.button?.window { s.dismiss() }
            return event
        }
    }
    @objc func toggle(){
        if pop.isShown {pop.performClose(nil);return}
        control.run()
        let b=item.button!
        guard let view = pop.contentViewController?.view else {return}
        view.layoutSubtreeIfNeeded()
        pop.contentSize = view.fittingSize
        pop.show(relativeTo:b.bounds,of:b,preferredEdge:.minY)
        alignBelowMenu()
    }
    private func alignBelowMenu() {
        guard pop.isShown, let button=item.button, let bar=button.window,
              let panel=pop.contentViewController?.view.window, let screen=bar.screen else {return}
        let bottom = bar.convertToScreen(button.convert(button.bounds,to:nil)).minY
        let top = min(bottom,screen.visibleFrame.maxY)
        var origin = panel.frame.origin
        origin.y = max(screen.visibleFrame.minY,top-panel.frame.height)
        if abs(origin.y-panel.frame.minY)>1 { panel.setFrameOrigin(origin) }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if !pop.isShown {toggle()};return true
    }
}
@main struct Main { @MainActor static func main() {
let app=NSApplication.shared
let delegate=Delegate()
app.delegate=delegate
app.setActivationPolicy(.accessory)
app.run()
}}
