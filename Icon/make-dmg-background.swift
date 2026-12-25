// Draws the background of the ScrlFlip.dmg window: a faint isometric floor grid that fades in from
// the top (the projection the promo's trackpad and mouse are drawn in), a chevron from the app to
// Applications and "Drag ScrlFlip onto Applications" under them, on Highlight, the light promo ground. Finder shows a disk
// image's background as one fixed picture (it can't switch with Light and Dark mode) and always draws the
// icons' names in black over it, so the window is always light, where those names read. Writes a 1x and a 2x PNG to the folder given (build.sh --dmg joins them into one TIFF).
// Run: swift Icon/make-dmg-background.swift <output folder>
//
// The layout matches the window build.sh sets up: 560 × 320 points, 112-point icons centred at
// (150, 136) and (410, 136), like the 112-point icon in the About window.
import AppKit

let width: CGFloat = 560, height: CGFloat = 320
let iconY: CGFloat = 136                 // icon centres, from the top
func hex(_ v: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255, blue: CGFloat(v & 0xff) / 255, alpha: 1) }
// Highlight (docs/PALETTE.md) for the ground; Radix sand, light, for the grid (ink-6), the chevron (ink-9)
// and the text (ink-11).
let ground = hex(0xfdfcfa), gridInk = hex(0xdad9d6), arrowInk = hex(0x8d8d86), ink = hex(0x63635e)
let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")

func render(scale: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    // Top-down coordinates, like Finder's icon positions.
    let flip = NSAffineTransform(); flip.translateX(by: 0, yBy: height); flip.scaleX(by: 1, yBy: -1); flip.concat()
    ground.setFill(); NSRect(x: 0, y: 0, width: width, height: height).fill()

    // The grid: lines of constant x and of constant y on the isometric ground plane, 20 units apart,
    // projected as in the isometric-technical-drawing kernel (x to the lower right, y to the lower left).
    let cos30 = cos(CGFloat.pi / 6), origin = NSPoint(x: width / 2, y: -60)
    func iso(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: origin.x + (x - y) * cos30, y: origin.y + (x + y) / 2) }
    let grid = NSBezierPath()
    for i in stride(from: CGFloat(-400), through: 600, by: 20) {
        grid.move(to: iso(i, -400)); grid.line(to: iso(i, 600))
        grid.move(to: iso(-400, i)); grid.line(to: iso(600, i))
    }
    grid.lineWidth = 0.5
    gridInk.setStroke(); grid.stroke()
    // The grid fades in from the top, as if the floor runs away from the viewer: hidden over the top
    // quarter, then full at the bottom edge. Its strength follows an sRGB ramp read in linear light
    // (an SVG luminance mask, as in the mockup), so it comes in slowly and firms up near the bottom.
    // Drawn as the ground laid back over the grid.
    let linear = { (c: CGFloat) in c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    let fadeStops = (0...16).map { CGFloat($0) / 16 }
    let fade = NSGradient(colors: [ground] + fadeStops.map { ground.withAlphaComponent(1 - linear($0)) },
                          atLocations: [0] + fadeStops.map { 0.25 + 0.75 * $0 }, colorSpace: .sRGB)!
    fade.draw(in: NSRect(x: 0, y: 0, width: width, height: height), angle: 90)

    // Between the icons, a chevron pointing right: the Mac's Control key symbol (⌃) turned on its side.
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 275, y: iconY - 10)); arrow.line(to: NSPoint(x: 285, y: iconY)); arrow.line(to: NSPoint(x: 275, y: iconY + 10))
    arrow.lineWidth = 2; arrow.lineCapStyle = .round; arrow.lineJoinStyle = .round
    arrowInk.setStroke(); arrow.stroke()

    // The instruction, centred under the icons and their names.
    let text = NSAttributedString(string: "Drag ScrlFlip onto Applications", attributes: [
        .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: ink])
    let size = text.size()
    // Drawn in a flipped context, so the text is flipped back around its own box.
    NSGraphicsContext.saveGraphicsState()
    let t = NSAffineTransform(); t.translateX(by: (width - size.width) / 2, yBy: 262 + size.height); t.scaleX(by: 1, yBy: -1); t.concat()
    text.draw(at: .zero)
    NSGraphicsContext.restoreGraphicsState()

    ctx.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

try render(scale: 1).write(to: out.appendingPathComponent("dmg-background.png"))
try render(scale: 2).write(to: out.appendingPathComponent("dmg-background@2x.png"))
print("Wrote dmg-background.png and @2x")
