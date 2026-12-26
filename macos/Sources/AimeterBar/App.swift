import AimeterCore
import AppKit
import SwiftUI

@main
struct AimeterBarApp: App {
    @StateObject private var store = Store()
    private static let menuBarIcon = makeMenuBarBoltIcon()

    var body: some Scene {
        MenuBarExtra {
            DashboardView(store: store)
        } label: {
            Image(nsImage: Self.menuBarIcon)
                .accessibilityLabel("aimeter")
        }
        .menuBarExtraStyle(.window)

        Window("aimeter Settings", id: "settings") {
            SettingsView(store: store)
        }
        .windowResizability(.contentSize)
    }

    /// Official aimeter lightning bolt (16x24 path) rendered as a macOS template icon.
    private static func makeMenuBarBoltIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: true) { rect in
            let bolt = NSBezierPath()
            let scale = (rect.height - 2) / 24.0
            let offsetX = (rect.width - 16 * scale) / 2.0
            let offsetY = (rect.height - 24 * scale) / 2.0
            let points: [(CGFloat, CGFloat)] = [(9, 0), (1, 14), (7, 14), (5, 24), (16, 9), (9, 9)]
            for (i, p) in points.enumerated() {
                let pt = NSPoint(x: offsetX + p.0 * scale, y: offsetY + p.1 * scale)
                if i == 0 { bolt.move(to: pt) } else { bolt.line(to: pt) }
            }
            bolt.close()
            NSColor.black.setFill()
            bolt.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
