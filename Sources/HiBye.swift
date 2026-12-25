import SwiftUI
import AppKit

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
    var loading = false
    var changed: (() -> Void)?
    func run(_ cmd:String = "status") {
        if !busy.isEmpty || (loading && cmd=="status") { return }
        if loading { DispatchQueue.main.asyncAfter(deadline:.now()+0.25) { self.run(cmd) }; return }
        loading = true
        if cmd != "status" { busy = cmd }
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/adctl")
        DispatchQueue.global().async {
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
struct Panel: View {
    @ObservedObject var model:Control
    var preview = false
    var night:Bool { model.active }
    var paper:Color {Color(night ? 0x261e1b:0xfffbf5)}
    var fg:Color {night ? Color(0xf7f4e9):ink}
    var accent:Color {Color(night ? 0xffcf54:0x58351e)}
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
        Button {model.run(command)} label:{
            HStack(spacing:10) {
                Image(systemName:icon).font(.system(size:17))
                VStack(alignment:.leading,spacing:0) {
                    Text(title).font(.system(size:20,weight:.bold,design:.rounded))
                    Text(sub).font(.system(size:10,weight:.medium))
                }
            }
        }.buttonStyle(Tile(bg:selected ? accent:fg.opacity(0.08),fg:selected ? paper:fg))
        .disabled(!model.busy.isEmpty).help(!model.scheduled ? sub : command=="stop" ? "Stop AnyDesk until 20:00":"Start AnyDesk and resume checks")
    }
    var body:some View {
        VStack(spacing:0){
            ZStack(alignment:.bottomTrailing) {
                Horizon(night:false).overlay(Horizon(night:true).opacity(night ? 1:0)).animation(.easeInOut(duration:0.48),value:night)
                VStack(alignment:.leading,spacing:7){
                    Text("HI  /  BYE").tracking(2.2).font(.system(size:10,weight:.bold))
                    Text(night ? "Free at last!" : "Back to work.").font(.system(size:24,weight:.medium,design:.serif))
                }.foregroundStyle(night ? .white:ink).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).padding(18)
                Greeting(night:night,preview:preview).padding(.trailing,5)
            }.frame(height:113)
            VStack(spacing:13){
                HStack(spacing:10){
                    key("hi","Stop AnyDesk","sun.max","stop",night)
                    key("bye","Start AnyDesk","moon.stars","start",!night)
                }
                VStack(spacing:3){
                    row("desktopcomputer","AnyDesk service",status,night && !model.online)
                    row("powerplug","Power",model.power.map{$0 ? "Plugged in":"On battery"} ?? "Unknown",model.power==false)
                    row("display","Stay awake on AC",model.awake.map{$0 ? "Enabled":"Disabled"} ?? "Unknown",model.awake==false)
                }
                Rectangle().fill(fg.opacity(0.13)).frame(height:1)
                HStack(spacing:12){
                    Image(systemName:"clock")
                    Text(!model.known ? "Check status" : !model.scheduled ? "Manual mode" : model.disabled ? "Schedule off" : night ? "Checking every 30 min":"Next start at 20:00")
                    Spacer()
                    Button {model.run()} label:{Image(systemName:"arrow.clockwise")}.help("Refresh")
                    Button {NSApp.terminate(nil)} label:{Image(systemName:"xmark.circle")}.help("Quit panel only")
                }.buttonStyle(.plain).font(.system(size:12,weight:.medium)).foregroundStyle(fg.opacity(0.78))
            }.padding(16).foregroundStyle(fg)
        }.frame(width:326).background(paper).environment(\.colorScheme,night ? .dark:.light)
    }
}
