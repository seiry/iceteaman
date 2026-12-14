import AppKit

enum TeaBottle {
    static let aspectRatio: CGFloat = 0.5
    static let liquidLevel: CGFloat = 0.6
    private static let capBottom: CGFloat = 0.825

    static func body(in rect: NSRect) -> NSBezierPath {
        let shape = Shape(rect)
        let path = NSBezierPath()
        let corner: CGFloat = 0.07
        path.move(to: shape.point(0, 0))
        path.line(to: shape.point(1 - corner * 2, 0))
        path.curve(to: shape.point(1, corner), controlPoint1: shape.point(1, 0), controlPoint2: shape.point(1, 0))
        path.line(to: shape.point(1, 0.3))
        path.curve(to: shape.point(0.92, 0.38), controlPoint1: shape.point(1, 0.34), controlPoint2: shape.point(0.92, 0.34))
        path.curve(to: shape.point(1, 0.46), controlPoint1: shape.point(0.92, 0.42), controlPoint2: shape.point(1, 0.42))
        path.line(to: shape.point(1, 0.58))
        path.curve(to: shape.point(0.44, 0.76), controlPoint1: shape.point(1, 0.7), controlPoint2: shape.point(0.44, 0.67))
        path.line(to: shape.point(0.44, 0.8))
        path.line(to: shape.point(-0.44, 0.8))
        path.line(to: shape.point(-0.44, 0.76))
        path.curve(to: shape.point(-1, 0.58), controlPoint1: shape.point(-0.44, 0.67), controlPoint2: shape.point(-1, 0.7))
        path.line(to: shape.point(-1, 0.46))
        path.curve(to: shape.point(-0.92, 0.38), controlPoint1: shape.point(-1, 0.42), controlPoint2: shape.point(-0.92, 0.42))
        path.curve(to: shape.point(-1, 0.3), controlPoint1: shape.point(-0.92, 0.34), controlPoint2: shape.point(-1, 0.34))
        path.line(to: shape.point(-1, corner))
        path.curve(to: shape.point(-1 + corner * 2, 0), controlPoint1: shape.point(-1, 0), controlPoint2: shape.point(-1, 0))
        path.close()
        return path
    }

    static func cap(in rect: NSRect) -> NSBezierPath {
        let shape = Shape(rect)
        let bottomLeft = shape.point(-0.52, capBottom)
        let topRight = shape.point(0.52, 1)
        let capRect = NSRect(x: bottomLeft.x, y: bottomLeft.y, width: topRight.x - bottomLeft.x, height: topRight.y - bottomLeft.y)
        let radius = capRect.width * 0.18
        return NSBezierPath(roundedRect: capRect, xRadius: radius, yRadius: radius)
    }

    static func liquidClip(in rect: NSRect) -> NSRect {
        NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * liquidLevel)
    }

    static func fitted(in bounds: NSRect, heightFraction: CGFloat) -> NSRect {
        let height = bounds.height * heightFraction
        let width = height * aspectRatio
        return NSRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2, width: width, height: height)
    }

    static func menuBarImage(full: Bool, accessibilityDescription: String?) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { bounds in
            let rect = fitted(in: bounds, heightFraction: 0.94)
            let stroke: CGFloat = 1.25
            NSColor.black.set()

            let outline = body(in: rect.insetBy(dx: stroke / 2, dy: stroke / 2))
            outline.lineWidth = stroke
            outline.lineJoinStyle = .round
            outline.stroke()
            cap(in: rect.insetBy(dx: stroke / 2, dy: 0)).fill()

            if full {
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(rect: liquidClip(in: rect)).addClip()
                body(in: rect.insetBy(dx: stroke * 1.6, dy: stroke * 1.6)).fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = accessibilityDescription
        return image
    }

    private struct Shape {
        let rect: NSRect

        init(_ rect: NSRect) { self.rect = rect }

        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: rect.midX + x * rect.width / 2, y: rect.minY + y * rect.height)
        }
    }
}
