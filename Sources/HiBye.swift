import SwiftUI
import AppKit
import CoreAudio
import Network

enum Output {
    static func check(_ action:String) -> Bool? {
        var device:AudioDeviceID = 0
        var n:UInt32 = 4
        var address = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDefaultOutputDevice,mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&address,0,nil,&n,&device)==0 else {return nil}
        let prefs = UserDefaults.standard
        address.mSelector = kAudioDevicePropertyDeviceUID
        var uid:Unmanaged<CFString>?
        n = UInt32(MemoryLayout.size(ofValue:uid))
        guard AudioObjectGetPropertyData(device,&address,0,nil,&n,&uid)==0,let uid else {return nil}
        let key = "MutedByHiBye." + (uid.takeRetainedValue() as String)
        address.mSelector = kAudioDevicePropertyMute
        address.mScope = kAudioDevicePropertyScopeOutput
        n=4
        var muted:UInt32=0
        func read() -> Bool { AudioObjectGetPropertyData(device,&address,0,nil,&n,&muted)==0 }
        guard read() else {return nil}
        let saved = prefs.bool(forKey:key)
        if action=="start" && muted==0 || action=="stop" && saved && muted==1 {
            var target:UInt32 = action=="start" ? 1:0
            guard AudioObjectSetPropertyData(device,&address,0,nil,4,&target)==0 else {return muted==1}
            if target==1 {prefs.set(true,forKey:key)}
            for _ in 0..<10 {
                Thread.sleep(forTimeInterval:0.03)
                if read() && muted==target {break}
            }
        }
        if action=="stop" && muted==0 {prefs.removeObject(forKey:key)}
        return muted==1
    }
}


extension Color {
    init(_ h: Int) { self.init(red: Double(h>>16)/255, green:Double(h>>8&255)/255, blue:Double(h&255)/255) }
}
func powerSettings(_ args:String...) -> String {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath:"/usr/bin/pmset")
    p.arguments = args
    p.standardOutput = pipe
    do { try p.run() } catch { return "" }
    return String(decoding:pipe.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
}
let ink = Color(0x382820)
@MainActor final class Control: ObservableObject {
    @Published var active = false
    @Published var online = false
    @Published var disabled = false
    @Published var scheduled = false
    @Published var busy = ""
    @Published var power: Bool?
    @Published var awake: Bool?
    @Published var known = false
    @Published var muted:Bool?
    @Published var network:Bool?
    @Published var warning = false
    @Published var pending = false
    private let monitor = NWPathMonitor()
    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let available = path.status == .satisfied
            DispatchQueue.main.async { self?.network = available }
        }
        monitor.start(queue:DispatchQueue(label:"HiBye.path"))
    }
    deinit { monitor.cancel() }
    var ready:Bool { known && online && active && network==true && muted==true && power==true && awake==true }
    func finishChecks() {
        guard pending else {return}
        pending = false
        warning = !ready
        if ready {beginDeparture()}
    }
    @Published var seconds = 0
    @Published var celebration: Date?
    @Published var lockFailed = false
    private var countdown: Task<Void,Never>?
    var requestLock: () -> Bool = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/login.framework/login",RTLD_LAZY),
              let symbol = dlsym(library,"SACLockScreenImmediate") else { return false }
        let lock = unsafeBitCast(symbol,to:(@convention(c) () -> Int32).self)
        return lock() == 0
    }
    func cancelLock() {
        pending = false
        warning = false
        countdown?.cancel()
        countdown = nil
        seconds = 0
        celebration = nil
    }
    func beginDeparture(at date:Date = Date()) {
        cancelLock()
        lockFailed = false
        seconds = 3
        if Calendar.current.component(.weekday,from:date) == 6 { celebration = date }
        countdown = Task { @MainActor in
            for remaining in [2,1,0] {
                do { try await Task.sleep(nanoseconds:1_000_000_000) } catch { return }
                guard !Task.isCancelled else { return }
                self.seconds = remaining
            }
            self.celebration = nil
            self.lockFailed = !self.requestLock()
            if self.lockFailed { NSSound.beep() }
        }
    }
    var loading = false
    var changed: (() -> Void)?
    func run(_ cmd:String = "status") {
        if !busy.isEmpty || (loading && cmd=="status") { return }
        if loading { DispatchQueue.main.asyncAfter(deadline:.now()+0.25) { self.run(cmd) }; return }
        loading = true
        if cmd != "status" { busy = cmd }
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/adctl")
        DispatchQueue.global().async {
            let muted = Output.check(cmd)
            let p = Process(), pipe = Pipe()
            p.executableURL = file; p.arguments = [cmd]; p.standardOutput = pipe
            var result = ""
            do {
                try p.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                if p.terminationStatus == 0 { result = String(decoding:data,as:UTF8.self) }
            } catch {}
            let output = result
            
            let current = powerSettings("-g","batt")
            let profile = powerSettings("-g","custom").components(separatedBy:"AC Power:").last ?? ""
            let timer = profile.split(separator:"\n").map { $0.split(whereSeparator: { $0.isWhitespace }) }.first { $0.first == "sleep" }?.last
            DispatchQueue.main.async {
                self.scheduled = FileManager.default.fileExists(atPath: file.resolvingSymlinksInPath().deletingLastPathComponent().appendingPathComponent("scheduled").path)
                self.power = current.isEmpty ? nil : current.contains("AC Power")
                self.awake = timer.map { $0 == "0" }
                self.known = output.contains("AnyDesk service:") && output.contains("Watch:")
                self.active = output.contains("Active")
                self.disabled = output.contains("Disabled")
                self.online = output.contains("service: Running")
                self.busy = ""; self.loading = false
                self.muted = muted
                if cmd=="start" { self.finishChecks() }
                self.changed?()
            }
        }
    }
}

struct Greeting: View {
    let night: Bool
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    private static let portraits: (NSImage,NSImage)? = {
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Hi Bye/Portraits")
        guard let hi = NSImage(contentsOf:folder.appendingPathComponent("hi.png")),
              let bye = NSImage(contentsOf:folder.appendingPathComponent("bye.png")) else { return nil }
        return (hi,bye)
    }()
    private static func vector(_ name:String) -> NSImage {
        let url = Bundle.main.url(forResource:name,withExtension:"svg") ??
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("assets/\(name).svg")
        return NSImage(contentsOf:url) ?? NSImage()
    }
    private static let art = (vector("hi"),vector("bye"))
    var body: some View {
        let custom = !preview && UserDefaults.standard.bool(forKey:"UsePersonalPortraits")
        let pair = custom ? Self.portraits ?? Self.art : Self.art
        TimelineView(.animation(minimumInterval:1/30,paused:reduced || preview)) { tick in
            let phase = reduced || preview ? 0 : sin(tick.date.timeIntervalSinceReferenceDate*1.5)
            ZStack(alignment:.bottom) {
                portrait(pair.0).opacity(night ? 0:1)
                portrait(pair.1).opacity(night ? 1:0)
            }
            .animation(reduced ? nil : .easeInOut(duration:0.55),value:night)
            .offset(y:3.2+phase)
        }.frame(width:125,height:113,alignment:.bottom).clipped().padding(.trailing,8).accessibilityHidden(true)
    }
    private func portrait(_ image:NSImage) -> some View {
        Image(nsImage:image).resizable().interpolation(.high).scaledToFit()
            .frame(width:120,height:111,alignment:.bottom)
    }
}

struct Horizon: View {
    let night: Bool
    var body: some View {
        LinearGradient(colors:night ? [Color(0x30231f),Color(0x593b2c)] : [Color(0xfffaf1),Color(0xffebc5)],startPoint:.topLeading,endPoint:.bottomTrailing)
    }
}
struct Tile: ButtonStyle {
    let bg:Color, fg:Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(maxWidth:.infinity).frame(height:54)
            .foregroundStyle(fg).background(bg,in:RoundedRectangle(cornerRadius:14))
            .opacity(configuration.isPressed ? 0.78 : 1).scaleEffect(configuration.isPressed ? 0.97:1)
    }
}
struct Friday: View {
    let start:Date
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        if !reduced {
            TimelineView(.animation(minimumInterval:1/60)) { tick in
                Canvas { context,size in
                    let time = tick.date.timeIntervalSince(start)
                    let colors = [0xffbe28,0xf87658,0x39bcb6,0xff8ea4,0xaa89e7]
                    for i in 0..<64 {
                        let t = time - Double(i%11)*0.038
                        if t < 0 {continue}
                        let side = i%2 == 0 ? 1.0 : -1.0
                        let x = (side > 0 ? 0:size.width) + side * (Double(i*37%153+24)*t+6*sin(6*t+Double(i)))
                        let y = size.height - Double(171+i*23%112)*t + 138*t*t
                        var c = context
                        c.translateBy(x:x,y:y)
                        c.rotate(by:.radians(t*Double(i%7+3)+Double(i)))
                        c.scaleBy(x:0.25+0.75*abs(cos(t*8+Double(i))),y:1)
                        c.fill(Path(roundedRect:CGRect(x:-2,y:-4,width:4,height:8),cornerRadius:1),with:.color(Color(colors[i%5])))
                    }
                }
            }.clipped().allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
struct Panel: View {
    @ObservedObject var model:Control
    var preview = false
    var night:Bool { model.active }
    var paper:Color {Color(night ? 0x261e1b:0xfffbf5)}
    var fg:Color {night ? Color(0xf7f4e9):ink}
    var accent:Color {Color(night ? 0xffcf54:0x58351e)}
    var headline:String {
        if model.pending {return "Checking…"}
        if model.warning {return "Not locked!"}
        if model.celebration != nil {return "Fri-yay!"}
        if model.seconds > 0 {return "All set!"}
        return night ? "Free at last!" : "Back to work."
    }
    var status:String {
        if !model.busy.isEmpty {return model.busy=="start" ? "Starting…" : "Stopping…"}
        if !model.known {return "Unavailable"}
        return model.online ? "Running":"Stopped"
    }
    func row(_ icon:String,_ title:String,_ value:String,_ warn:Bool=false)->some View {
        HStack(spacing:9){
            Image(systemName:icon).frame(width:16).foregroundStyle(accent)
            Text(title)
            Spacer()
            Text(value).fontWeight(.medium).foregroundStyle(warn ? Color(night ? 0xffc28c:0xa14727) : fg)
        }.font(.system(size:12.5)).frame(height:23)
    }
    func key(_ title:String,_ sub:String,_ icon:String,_ command:String,_ selected:Bool)->some View {
        Button {
            if command == "start" { model.cancelLock(); model.lockFailed=false; model.pending=true }
            else { model.cancelLock(); model.lockFailed = false }
            model.run(command)
        } label:{
            HStack(spacing:10) {
                Image(systemName:icon).font(.system(size:17))
                VStack(alignment:.leading,spacing:0) {
                    Text(title).font(.system(size:20,weight:.bold,design:.rounded))
                    Text(sub).font(.system(size:10,weight:.medium))
                }
            }
        }.buttonStyle(Tile(bg:selected ? accent:fg.opacity(0.08),fg:selected ? paper:fg))
        .disabled(!model.busy.isEmpty || model.seconds > 0).help(!model.scheduled ? sub : command=="stop" ? "Stop AnyDesk until 20:00":"Mute and check before locking")
    }
    var body:some View {
        VStack(spacing:0){
            ZStack(alignment:.bottomTrailing) {
                Horizon(night:false).overlay(Horizon(night:true).opacity(night ? 1:0)).animation(.easeInOut(duration:0.48),value:night)
                VStack(alignment:.leading,spacing:7){
                    Text("HI  /  BYE").tracking(2.2).font(.system(size:10,weight:.bold))
                    Text(headline).font(.system(size:24,weight:.medium,design:.serif))
                }.foregroundStyle(night ? .white:ink).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).padding(18)
                Greeting(night:night,preview:preview).padding(.trailing,5)
            }.frame(height:113).overlay { if let date = model.celebration { Friday(start:date) } }
            VStack(spacing:13){
                HStack(spacing:10){
                    key("hi","Stop AnyDesk","sun.max","stop",night)
                    key("bye","Start & lock","moon.stars","start",!night)
                }
                VStack(spacing:3){
                    row("desktopcomputer","AnyDesk service",status,(night || model.warning) && !model.online)
                    row("powerplug","Power",model.power.map{$0 ? "Plugged in":"On battery"} ?? "Unknown",model.power != true)
                    row("network","Network path",model.network.map{$0 ? "Available":"Offline"} ?? "Unknown",model.network != true)
                    row("speaker.wave.2","Audio",model.muted.map{$0 ? "Muted":"Unmuted"} ?? "Unknown",model.warning && model.muted != true)
                    row("display","Stay awake on AC",model.awake.map{$0 ? "Enabled":"Disabled"} ?? "Unknown",model.awake != true)
                }
                Rectangle().fill(fg.opacity(0.13)).frame(height:1)
                HStack(spacing:12){
                    if model.warning {
                        Button("Lock anyway") { model.warning=false; model.lockFailed = !model.requestLock() }.fontWeight(.bold)
                        Spacer()
                        Button("Retry") {model.warning=false;model.pending=true;model.run("start")}
                        Button("Cancel") {model.cancelLock()}
                    } else if model.pending {
                        ProgressView().controlSize(.small)
                        Text("Ready to leave?")
                        Spacer()
                        Button("Cancel") {model.cancelLock()}
                    } else if model.seconds > 0 {
                        Image(systemName:"lock.fill")
                        Text("Locking in \(model.seconds)s").monospacedDigit()
                        Spacer()
                        Button("Cancel") { model.cancelLock() }.fontWeight(.bold).keyboardShortcut(.cancelAction)
                    } else if model.lockFailed {
                        Text("Lock manually · ⌃⌘Q")
                        Spacer()
                        Button("Dismiss") { model.lockFailed = false }
                    } else {
                    Image(systemName:"clock")
                    Text(!model.known ? "Check status" : !model.scheduled ? "Manual mode" : model.disabled ? "Schedule off" : night ? "Checking every 30 min":"Next start at 20:00")
                    Spacer()
                    Button {model.run()} label:{Image(systemName:"arrow.clockwise")}.help("Refresh")
                    Button {NSApp.terminate(nil)} label:{Image(systemName:"xmark.circle")}.help("Quit panel only")
                    }
                }.buttonStyle(.plain).font(.system(size:12,weight:.medium)).foregroundStyle(fg.opacity(0.78))
            }.padding(16).foregroundStyle(fg)
        }.frame(width:326).background(paper).environment(\.colorScheme,night ? .dark:.light)
    }
}
