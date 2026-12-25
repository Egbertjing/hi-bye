import SwiftUI
@main struct Render {
@MainActor static func main(){
let _=NSApplication.shared
let a=Control(), b=Control()
a.scheduled=true;b.scheduled=true;a.known=true;b.known=true;b.active=true;b.online=true;a.power=true;b.power=true;a.awake=true;b.awake=true
a.network=true;b.network=true;a.muted=false;b.muted=true;b.seconds=3
let view=HStack(spacing:12){Panel(model:a,preview:true).clipShape(RoundedRectangle(cornerRadius:18));Panel(model:b,preview:true).clipShape(RoundedRectangle(cornerRadius:18))}.padding(12).background(Color(0xe7e6df))
let r=ImageRenderer(content:view)
r.scale=2
let data=NSBitmapImageRep(cgImage:r.cgImage!).representation(using:.png,properties:[:])!
try! data.write(to:URL(fileURLWithPath:"assets/preview.png"))
}}
