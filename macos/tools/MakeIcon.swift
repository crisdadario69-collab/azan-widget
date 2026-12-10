import AppKit
import SwiftUI

/// Generates the macOS app icon from the same crescent artwork as the Android launcher icon.
@main
struct MakeIcon {
    static func main() {
        let gold = Color(argb: 0xFFFBBF24)
        let crescent = VectorArt(viewBox: CGSize(width: 108, height: 108), shapes: [
            .init(path: SVGPath.path("M66,62A18,18 0,1 1,48 36A13.8,13.8 0,0 0,66 62Z"),
                  fill: gold, stroke: nil, width: 0),
            .init(path: SVGPath.path("M64,34V40 M61,37H67"),
                  fill: nil, stroke: .white, width: 2.4),
        ])

        let content = ZStack {
            RoundedRectangle(cornerRadius: 200, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(argb: 0xFF2A1F4E), Color(argb: 0xFF0E0C1C)],
                    startPoint: .bottomLeading,
                    endPoint: .topTrailing
                ))
                .overlay(
                    RoundedRectangle(cornerRadius: 200, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 6)
                )
                .padding(64)
            VectorIcon(art: crescent)
                .frame(width: 620, height: 620)
                .offset(x: 16, y: 6)
        }
        .frame(width: 1024, height: 1024)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            print("failed")
            return
        }
        let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Icon/AppIcon-1024.png"
        try? png.write(to: URL(fileURLWithPath: out))
        print("wrote \(out)")
    }
}
