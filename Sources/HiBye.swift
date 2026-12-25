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
    var body: some View {
        if !preview, let pair = Self.portraits {
            TimelineView(.animation(minimumInterval:1/30,paused:reduced)) { tick in
                let phase = reduced ? 0 : sin(tick.date.timeIntervalSinceReferenceDate*1.5)
                ZStack {
                    portrait(pair.0).offset(x:-5)
                    portrait(pair.1).opacity(night ? 1:0)
                }
                .animation(reduced ? nil : .easeInOut(duration:0.55),value:night)
                .frame(width:100,height:100)
                .offset(y:0.65*phase)
                .clipShape(RoundedRectangle(cornerRadius:15,style:.continuous))
            }.frame(width:100,height:100).padding(.trailing,9).padding(.bottom,6)
            .accessibilityHidden(true)
        } else {
            fallback
        }
    }
    private func portrait(_ image:NSImage) -> some View {
        Image(nsImage:image).resizable().interpolation(.high).scaledToFill()
            .frame(width:102,height:102)
    }
    private var fallback: some View {
        Pose(p: night ? 1:0, still: reduced || preview)
            .animation(reduced || preview ? nil : .timingCurve(0.25,0.8,0.25,1,duration:0.68), value:night)
            .frame(width:138,height:113).clipped().accessibilityHidden(true)
    }
}

struct Pose: View, Animatable {
    var p:Double
    let still:Bool
    var animatableData:Double {
        get { p }
        set { p = newValue }
    }
    var body:some View {
        TimelineView(.animation(minimumInterval:1/30,paused:still)) { tick in
            let breath = still ? 0 : sin(tick.date.timeIntervalSinceReferenceDate * 1.5)
            Drawing(p:p,breath:breath)
        }
    }
}

struct Drawing: View {
    let p:Double
    let breath:Double
    var body:some View {
        Canvas { c,_ in
            let gold = Gradient(colors:[Color(0xfff273),Color(0xffcf28),Color(0xe99713)])
            let yellow = Color(0xffd335)
            func egg(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color? = nil){
                let path=Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
                if let color { c.fill(path,with:.color(color)) }
                else { c.fill(path,with:.radialGradient(gold,center:CGPoint(x:x-w*0.19,y:y-h*0.25),startRadius:0,endRadius:w*0.85)) }
            }
            func line(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ width:Double){
                var s=Path()
                s.move(to:CGPoint(x:x,y:y));s.addLine(to:CGPoint(x:a,y:b))
                c.stroke(s,with:.color(yellow),style:StrokeStyle(lineWidth:width,lineCap:.round))
            }
            c.translateBy(x:69,y:63-14*p+0.85*breath)
            let scale=1.36-0.41*p
            c.scaleBy(x:scale,y:scale)
            let base=c
            egg(4,63,55+11*p,111)
            egg(-6,80,40,81,Color(0xffed86))
            for side in [-1.0,1.0] {
                c=base
                c.scaleBy(x:side,y:1)
                c.translateBy(x:21,y:43)
                c.rotate(by:.degrees(109*(1-p)))
                line(0,0,16,1,15);line(16,1,26,-19,15)
                line(24,-24,20,-41,6);line(27,-24,38,-39,6)
                egg(26,-19,21,20);line(19,-20,26,-17,5)
            }
            c=base
            c.rotate(by:.degrees(24-10*p))
            for side in [-1.0,1.0] {
                let face=c
                c.scaleBy(x:side,y:1)
                c.translateBy(x:16,y:-29)
                c.rotate(by:.degrees(17+side*6))
                egg(0,0,15,36)
                c=face
            }
            var face=Path()
            face.move(to:CGPoint(x:-24,y:-10))
            face.addCurve(to:CGPoint(x:20,y:-16),control1:CGPoint(x:-22,y:-26),control2:CGPoint(x:10,y:-25))
            face.addCurve(to:CGPoint(x:22,y:21),control1:CGPoint(x:26,y:-5),control2:CGPoint(x:23,y:14))
            face.addCurve(to:CGPoint(x:-31,y:25),control1:CGPoint(x:9,y:35),control2:CGPoint(x:-25,y:44))
            face.addCurve(to:CGPoint(x:-24,y:-10),control1:CGPoint(x:-35,y:16),control2:CGPoint(x:-27,y:5))
            c.fill(face,with:.radialGradient(gold,center:CGPoint(x:-15,y:-12),startRadius:2,endRadius:59))
            let black=Color(0x211e1c)
            var mouth=Path()
            mouth.move(to:CGPoint(x:-15,y:28))
            mouth.addQuadCurve(to:CGPoint(x:15,y:14),control:CGPoint(x:5,y:28))
            mouth.addQuadCurve(to:CGPoint(x:-15,y:28),control:CGPoint(x:5,y:25+20*p))
            c.fill(mouth,with:.color(black.opacity(p)))
            egg(0,29+6*p,12*p,19*p,Color(0xf26b57))
            let nose=c
            c.translateBy(x:-13,y:19-3*p)
            c.rotate(by:.degrees(-13))
            c.fill(Path(ellipseIn:CGRect(x:-12,y:-9,width:24,height:18)),with:.linearGradient(Gradient(colors:[Color(0xca6620),Color(0x742006)]),startPoint:CGPoint(x:-6,y:-9),endPoint:CGPoint(x:5,y:8)))
            c=nose
            c.fill(Path(CGRect(x:-14,y:-15,width:28,height:16)),with:.color(black))
            for x in [-13.0,13.0] {
                egg(x,-7,24,23,black);egg(x,-7,13,13,.white)
                egg(x,-7,7.5,7.5,Color(0x28babc));egg(x,-7,4,4,Color(0x103842))
            }
        }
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
