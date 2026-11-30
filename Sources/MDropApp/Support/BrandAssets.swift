import AppKit

enum BrandAssets {
    static func menuBarImage(
        bundle: Bundle = .main
    ) -> NSImage? {
        if let url = bundle.url(
            forResource: "HydrogenMenuBarTemplate",
            withExtension: "png"
        ),
        let image = NSImage(contentsOf: url) {
            image.size = NSSize(width: 18, height: 18)
            image.accessibilityDescription = "Hydrogen"
            return asMenuBarTemplate(image)
        }
        return makeVectorMenuBarTemplate()
    }

    @MainActor
    static func applicationIcon(
        bundle: Bundle = .main
    ) -> NSImage? {
        if let image = bundle.image(forResource: NSImage.Name("AppIcon")) {
            return image
        }
        if let url = bundle.url(
            forResource: "AppIcon",
            withExtension: "icns"
        ),
        let image = NSImage(contentsOf: url) {
            return image
        }
        return NSApp?.applicationIconImage
    }

    static func asMenuBarTemplate(
        _ image: NSImage
    ) -> NSImage {
        image.isTemplate = true
        return image
    }

    private static func makeVectorMenuBarTemplate() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.setFill()
            NSBezierPath(
                roundedRect: NSRect(x: 2, y: 2.5, width: 3.5, height: 13),
                xRadius: 1.5,
                yRadius: 1.5
            ).fill()
            NSBezierPath(
                roundedRect: NSRect(x: 12.5, y: 2.5, width: 3.5, height: 13),
                xRadius: 1.5,
                yRadius: 1.5
            ).fill()
            NSBezierPath(
                roundedRect: NSRect(x: 5, y: 8.25, width: 8, height: 1.5),
                xRadius: 0.75,
                yRadius: 0.75
            ).fill()
            NSBezierPath(ovalIn: NSRect(x: 7, y: 7, width: 4, height: 4)).fill()
            return true
        }
        image.accessibilityDescription = "Hydrogen"
        return asMenuBarTemplate(image)
    }
}
