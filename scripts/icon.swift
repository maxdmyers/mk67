// Draws the app icon: one key from the board, lit from underneath.
// Usage: swift scripts/icon.swift <folder.iconset>
import AppKit
import SwiftUI

struct Icon: View {
    private let cream = Color(red: 0.925, green: 0.910, blue: 0.870)
    private let navy = Color(red: 0.14, green: 0.17, blue: 0.42)
    private let lights = Gradient(colors: [
        Color(red: 0.25, green: 0.85, blue: 0.50), Color(red: 0.20, green: 0.70, blue: 1.00),
        Color(red: 0.35, green: 0.35, blue: 1.00), Color(red: 0.75, green: 0.35, blue: 1.00),
    ])

    private func shape(_ r: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: r, style: .continuous) }
    private func shade(_ a: Double, _ b: Double) -> LinearGradient {
        LinearGradient(colors: [cream.mix(with: .black, by: a), cream.mix(with: .black, by: b)], startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        ZStack {
            // White case
            shape(185)
                .fill(LinearGradient(colors: [Color(white: 0.99), Color(white: 0.87)], startPoint: .top, endPoint: .bottom))
            // Light spills from the front edge of the key
            ZStack {
                shape(110).fill(LinearGradient(gradient: lights, startPoint: .leading, endPoint: .trailing))
                    .frame(width: 590, height: 300).offset(y: 205).blur(radius: 38)
                shape(110).fill(.black.opacity(0.28)).frame(width: 610, height: 600).offset(y: 14).blur(radius: 22)
                Capsule().fill(LinearGradient(gradient: lights, startPoint: .leading, endPoint: .trailing))
                    .frame(width: 540, height: 80).offset(y: 312).blur(radius: 14)
                Capsule().fill(.white).frame(width: 260, height: 30).offset(y: 326).blur(radius: 13)
            }
            .frame(width: 824, height: 824).clipShape(shape(185))
            // Key
            shape(112).fill(shade(0.16, 0.40)).frame(width: 610, height: 610).offset(y: 2)
            shape(98).fill(shade(0.05, 0))
                .overlay { shape(98).strokeBorder(.white.opacity(0.6), lineWidth: 4) }
                .frame(width: 520, height: 484).offset(y: -38)
            Text("M").font(.custom("Lucida Grande", fixedSize: 330)).foregroundStyle(navy).offset(y: -44)
        }
        .frame(width: 824, height: 824)
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 20, y: 10)
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let dir = URL(fileURLWithPath: CommandLine.arguments[1])
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let r = ImageRenderer(content: Icon())
            r.scale = CGFloat(size * scale) / 1024
            let png = NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
            try! png.write(to: dir.appending(path: "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"))
        }
    }
}
