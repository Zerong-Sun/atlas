// Offline macOS layout tool. Run from fatequest with swift tools/steam/store_art.swift.
import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let output = root.appendingPathComponent("build/p2-20261220/store")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let river = NSImage(contentsOf: root.appendingPathComponent("docs/steam/art/river.png"))!
let icon = NSImage(contentsOf: root.appendingPathComponent("assets/art/fatequest.png"))!

func draw(_ name: String, _ w: Int, _ h: Int, _ paint: (CGFloat,CGFloat)->Void) throws {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide:w, pixelsHigh:h, bitsPerSample:8,
        samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:image)
    NSGraphicsContext.current?.imageInterpolation = .high
    paint(CGFloat(w), CGFloat(h))
    NSGraphicsContext.restoreGraphicsState()
    let jpg = name.hasSuffix(".jpg")
    let data = image.representation(using:jpg ? .jpeg : .png, properties:[.compressionFactor:0.96])!
    try data.write(to: output.appendingPathComponent(name))
}

func title(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
    let glow = NSShadow()
    glow.shadowBlurRadius = width * 0.017
    glow.shadowOffset = NSSize(width:0,height: -width * 0.006)
    glow.shadowColor = NSColor.black.withAlphaComponent(0.7)
    func line(_ text:String, _ name:String, _ dy:CGFloat, _ size:CGFloat, _ tracking: CGFloat, _ color:NSColor) {
        let words = NSAttributedString(string:text, attributes:[
            .font:NSFont(name:name,size:size*width)!, .foregroundColor:color,
            .kern:tracking*width, .shadow:glow])
        let box = words.size()
        words.draw(at:NSPoint(x:x-(box.width-tracking*width)*0.5, y:y+dy*width-box.height*0.5))
    }
    line("远行之书","STSongti-SC-Bold",0.055,0.232,0.012,NSColor(red:1,green:0.955,blue:0.771,alpha:1))
    line("FATEQUEST","Georgia-Bold",-0.144,0.085,0.027,NSColor(red:1,green:0.79,blue:0.42,alpha:1))
}

for (name,w,h) in [("header",920,430),("small",462,174),("main",1232,706),("vertical",748,896),
                   ("library",600,900),("hero",3840,1240),("background",1438,810)] {
    try draw(name+".png",w,h) { width,height in
        let portrait = width < height
        let scale = max(width/river.size.width, height/river.size.height)
        let rect = NSRect(x:width-river.size.width*scale, y:(height-river.size.height*scale)*0.60,
                          width:river.size.width*scale, height:river.size.height*scale)
        river.draw(in:rect)
        if portrait {
            let shade = NSColor(red:0.012,green:0.114,blue:0.123,alpha:1)
            NSGradient(starting:shade, ending:shade.withAlphaComponent(0))!.draw(
                in:NSRect(x:0,y:0,width:width,height:height*0.45),angle:90)
            title(width*0.50,height*0.185,width*0.81)
        } else if !["hero","background"].contains(name) {
            title(width*0.222,height*0.49,width*0.385)
        }
    }
}
try draw("logo.png",1280,540) { w,h in title(w/2,h/2,w*0.95) }
for (name,size) in [("shortcut.png",256), ("app.jpg",184)] {
    try draw(name,size,size) { w,h in icon.draw(in:NSRect(x:0,y:0,width:w,height:h)) }
}
