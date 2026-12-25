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
let ink = Color(0x193932)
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
    private static let start = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1/60, paused: reduced || preview)) { tick in
            let t = reduced || preview ? 0 : abs(tick.date.timeIntervalSince(Self.start))
            let u = min(1.0,max(0.0,0.5 - 1.15*cos(t * .pi/3)))
            let p = u*u*(3-2*u)
            Pose(p: (reduced || preview ? (night ? 1:0):p), time: reduced || preview ? 0:t)
        }.frame(width:134,height:113).clipped().accessibilityHidden(true)
    }
}

struct Pose: View {
    let p:Double
    let time:Double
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
            c.translateBy(x:66,y:67-11*p+1.3*sin(time*3))
            let scale=1.31-0.31*p
            c.scaleBy(x:scale,y:scale)
            let base=c
            egg(2,70,60,103)
            egg(-3,77,38,76,Color(0xffed86))
            for side in [-1.0,1.0] {
                c=base
                c.scaleBy(x:side,y:1)
                c.translateBy(x:21,y:43)
                c.rotate(by:.degrees(108*(1-p)+4*sin(5*time)*side))
                line(0,0,16,1,14);line(16,1,25,-20,13)
                line(23,-23,18,-39,6);line(26,-23,34,-37,6)
                egg(25,-20,20,19);line(19,-20,26,-18,5)
            }
            c=base
            c.rotate(by:.degrees(24-12*p+2*sin(time*2)))
            line(-13,-17,-19,-42,14);line(13,-17,23,-42,14)
            egg(0,0,57,62);egg(-9,13,51,37)
            let black=Color(0x211e1c)
            var mouth=Path()
            mouth.move(to:CGPoint(x:-15,y:28))
            mouth.addQuadCurve(to:CGPoint(x:15,y:14),control:CGPoint(x:5,y:28))
            mouth.addQuadCurve(to:CGPoint(x:-15,y:28),control:CGPoint(x:5,y:25+20*p))
            c.fill(mouth,with:.color(black.opacity(p)))
            egg(0,29+5*p,12*p,17*p,Color(0xf26b57))
            egg(-16,16,23,16,Color(0x903410))
            egg(-19,13,10,5,Color(0xbe5522))
            c.fill(Path(CGRect(x:-14,y:-14,width:28,height:14)),with:.color(black))
            let blink=1-0.94*pow(max(0,-cos(time*2.1)),80)
            for x in [-13.0,13.0] {
                egg(x,-7,24,23,black);egg(x,-7,13,13*blink,.white)
                egg(x,-7,7.5,7.5*blink,Color(0x28babc));egg(x,-7,4,4*blink,Color(0x103842))
            }
        }
    }
}
struct Horizon: View {
    let night: Bool
    var body: some View {
        Canvas { c,size in
            let w=size.width, h=size.height
            let sky = night ? [Color(0x142337),Color(0x435675)] : [Color(0xdbe7dd),Color(0xffecd0)]
            c.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:sky),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            let sun=CGPoint(x:w-48,y:34)
            for radius in [36.0,25.0,14.0] {
                let r=CGRect(x:sun.x-radius,y:sun.y-radius,width:radius*2,height:radius*2)
                let color=night ? Color(0xffebbd):Color(0xf9b467)
                c.fill(Path(ellipseIn:r),with:.color(color.opacity(radius==14 ? 1:0.12)))
            }
            if night {
                c.fill(Path(ellipseIn:CGRect(x:sun.x-5,y:sun.y-18,width:25,height:25)),with:.color(Color(0x2b3c54)))
                for (x,y) in [(167,16),(238,39),(213,27),(304,54),(184,48),(313,14)] {
                    let pt=CGPoint(x:x,y:y)
                    c.draw(Text("✦").font(.system(size:x==213 ? 12:7)).foregroundColor(Color(0xf5e4be)),at:pt)
                }
            }
            for i in 0...2 {
                let y = [81.0,99,111][i]
                var p=Path()
                p.move(to:CGPoint(x:0,y:y))
                p.addCurve(to:CGPoint(x:w,y:y-24),control1:CGPoint(x:124,y:y+50-Double(i)*23),control2:CGPoint(x:205,y:y-65+Double(i)*38))
                p.addLine(to:CGPoint(x:w,y:h));p.addLine(to:CGPoint(x:0,y:h));p.closeSubpath()
                let hills = night ? [0x344969,0x213954,0x132b3f]:[0x98b1a3,0x628779,0x2e564d]
                c.fill(p,with:.color(Color(hills[i])))
            }
        }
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
    var paper:Color {Color(night ? 0x132b3f:0xf9f8f2)}
    var fg:Color {night ? Color(0xf7f4e9):ink}
    var accent:Color {Color(night ? 0xc1e7d6:0x285d4f)}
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
                Horizon(night:night)
                VStack(alignment:.leading,spacing:7){
                    Text("HI  /  BYE").tracking(2.2).font(.system(size:10,weight:.bold))
                    Text(night ? "Off the clock." : "Welcome back.").font(.system(size:24,weight:.medium,design:.serif))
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
