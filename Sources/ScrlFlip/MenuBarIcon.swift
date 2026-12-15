import AppKit

// MARK: - Menu bar icon

/// The menu bar icon: a hand on a trackpad, or a mouse (SF Symbols), drawn as a template image.
///
/// Each symbol is placed by its ink, not its frame: the drawn pixels are centred in the menu bar slot,
/// like the system's own menu bar icons, then moved by a small optical offset where its shape needs one.
/// Everything lands on whole pixels of the display that draws it, since a symbol between two pixels is
/// smeared across both. That shows most on a 1x display (one pixel per point), which gets its own sizes:
/// there a symbol's strokes only stay sharp at some sizes.
enum MenuBarIcon {
    /// How a symbol is drawn on one kind of display.
    struct Look {
        var size: CGFloat
        /// Optical offset from the ink's centre, in points (positive is right and down).
        var right: CGFloat = 0
        var down: CGFloat = 0
    }

    /// Looks for a 1x display (one pixel per point) and a Retina one. They differ because at 1x a nudge
    /// is a whole pixel, and a symbol's strokes only stay sharp at some sizes (for the trackpad 15 and
    /// 15.25 are crisp; 15.5 is soft).
    static func look(_ mode: ScrollMode, retina: Bool) -> Look {
        switch (mode, retina) {
        // The trackpad is drawn a size up from the mouse: its outline is light and reads small. Its weight
        // is at the top left (the pad's corner and the fingertip), so it's moved a little down and right to
        // look centred: half a point down on Retina, one whole pixel at 1x. Bigger nudges read as low.
        // The mouse is symmetric, so it sits exactly centred by its ink.
        case (.trackpad, true): return Look(size: 15.5, right: 1, down: 0.5)
        case (.trackpad, false): return Look(size: 15.25, right: 1, down: 1)
        case (.mouse, true): return Look(size: 14.5)
        case (.mouse, false): return Look(size: 14.25)
        }
    }

    /// The canvas: as wide as the menu bar slot, and a whole, even number of points tall, so the button
    /// centres it on whole points.
    static let canvasHeight: CGFloat = 22

    static func image(_ mode: ScrollMode, slotWidth: CGFloat, look override: Look? = nil) -> NSImage {
        let canvas = NSSize(width: slotWidth, height: canvasHeight)
        let image = NSImage(size: canvas, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let scale = abs(ctx.userSpaceToDeviceSpaceTransform.a)
            let look = override ?? Self.look(mode, retina: scale >= 1.5)
            guard let symbol = NSImage(systemSymbolName: mode.symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: look.size, weight: .medium))
            else { return false }
            let ink = inkBounds(symbol, scale: max(1, scale.rounded()))
            // Where the symbol's frame goes so its ink is centred, plus the offset (y runs up here).
            let origin = CGPoint(x: canvas.width / 2 - ink.midX + look.right,
                                 y: canvas.height / 2 - ink.midY - look.down)
            // Onto whole device pixels.
            let device = ctx.convertToDeviceSpace(origin)
            let snapped = ctx.convertToUserSpace(CGPoint(x: device.x.rounded(), y: device.y.rounded()))
            symbol.draw(in: NSRect(origin: snapped, size: symbol.size))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ScrlFlip"
        return image
    }

    /// The box around the symbol's visible pixels when drawn at `scale`, in points, y up.
    private static func inkBounds(_ symbol: NSImage, scale: CGFloat) -> CGRect {
        let size = symbol.size
        let full = CGRect(origin: .zero, size: size)
        let w = Int((size.width * scale).rounded(.up)), h = Int((size.height * scale).rounded(.up))
        guard w > 0, h > 0, let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return full }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        symbol.draw(in: full)
        NSGraphicsContext.restoreGraphicsState()
        var minX = w, maxX = -1, minY = h, maxY = -1
        for y in 0..<h {
            for x in 0..<w where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.25 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX else { return full }
        // Bitmap rows run down from the top; the box is returned with y up, like the canvas.
        return CGRect(x: CGFloat(minX) / scale, y: size.height - CGFloat(maxY + 1) / scale,
                      width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale)
    }
}
