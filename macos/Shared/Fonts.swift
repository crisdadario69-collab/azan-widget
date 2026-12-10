import CoreText
import SwiftUI

/// Noto Sans Arabic is bundled so Persian text and digits look the same on every Mac
/// (the system fallback font is calligraphic and varies between macOS versions).
enum AzanFont {
    private static var registered = false

    static func register() {
        guard !registered else { return }
        if let url = Bundle.main.url(forResource: "NotoSansArabic", withExtension: "ttf", subdirectory: "Fonts") {
            register(url: url)
        } else {
            registered = true
        }
    }

    static func register(url: URL) {
        guard !registered else { return }
        registered = true
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    static func regular(_ size: CGFloat) -> Font {
        register()
        return .custom("NotoSansArabic-Regular", size: size)
    }

    static func bold(_ size: CGFloat) -> Font {
        register()
        return .custom("NotoSansArabic-Regular_Bold", size: size)
    }
}
