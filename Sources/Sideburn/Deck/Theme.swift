import AppKit
import SwiftUI

/// Colours, type and artwork from `Design/Sideburn/screens/MetalDeck.elyx`.
enum Theme {
    static let ink = Color(red: 0.122, green: 0.165, blue: 0.078)
    static let segment = Color(red: 0.173, green: 0.227, blue: 0.102)
    static let caption = Color(red: 0.255, green: 0.298, blue: 0.173)
    static let lcdPaper = Color(red: 0.933, green: 0.949, blue: 0.863)
    static let text = Color(red: 0.086, green: 0.125, blue: 0.165)
    static let quietText = Color(red: 0.267, green: 0.322, blue: 0.373)
    static let wave = Color(red: 0.376, green: 0.443, blue: 0.282)
    static let brightLight = Color(red: 0.68, green: 0.98, blue: 0.35)
    static let red = Color(red: 0.702, green: 0.125, blue: 0.047)
    static let redLight = Color(red: 1, green: 0.231, blue: 0.122)
    static let named = Color(red: 0.106, green: 0.416, blue: 0.204)
    static let selection = LinearGradient(
        colors: [Color(red: 0.275, green: 0.337, blue: 0.173), segment], startPoint: .top, endPoint: .bottom)

    static func label(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "LucidaGrande-Bold" : "LucidaGrande", fixedSize: size)
    }
    static let digits = Font.custom("DSEG7Classic-Bold", fixedSize: 54)
    static func message(_ size: CGFloat) -> Font { .custom("Doto-Black", fixedSize: size) }

    /// The app's own resources, or the built app's when tests draw the screens.
    @MainActor static var resources = Bundle.main
    @MainActor private static var loadedArtwork: [String: Image] = [:]

    /// Bundled by `scripts/build-app.sh`. Kept once loaded, because views ask on every redraw.
    @MainActor static func artwork(_ name: String) -> Image {
        if let image = loadedArtwork[name] { return image }
        guard let url = resources.url(forResource: name, withExtension: "svg"), let file = NSImage(contentsOf: url)
        else { return Image(systemName: "questionmark.square.dashed") }
        let image = Image(nsImage: file)
        loadedArtwork[name] = image
        return image
    }

    static func time(_ seconds: Double, padded: Bool = false) -> String {
        let whole = Int(seconds)
        return String(format: padded ? "%02d:%02d" : "%d:%02d", whole / 60, whole % 60)
    }
}

extension View {
    /// Places a view by its top-left corner, as the design does.
    func at(_ x: CGFloat, _ y: CGFloat) -> some View { offset(x: x, y: y) }
}
