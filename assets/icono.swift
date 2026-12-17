// Dibuja el icono de Squared Focus: un cuadrado con un «²», concentración al cuadrado.
// Uso: swift assets/icono.swift <carpeta-salida>  → AppIcon.iconset con todos los tamaños y icono-1024.png
import AppKit

func dibujar(_ lado: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(lado), pixelsHigh: Int(lado), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let c = NSGraphicsContext.current!.cgContext
    let k = lado / 1024
    c.scaleBy(x: k, y: k)
    // Cuerpo con la rejilla de iconos de macOS: 824 de lado y esquinas de 185.
    let cuerpo = CGRect(x: 100, y: 100, width: 824, height: 824)
    let forma = CGPath(roundedRect: cuerpo, cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.28).cgColor)
    c.addPath(forma); c.setFillColor(NSColor.black.cgColor); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(forma); c.clip()
    let degradado = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(srgbRed: 0.33, green: 0.58, blue: 1.00, alpha: 1).cgColor,
        NSColor(srgbRed: 0.13, green: 0.30, blue: 0.86, alpha: 1).cgColor] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(degradado, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    c.restoreGState()
    // El cuadrado.
    let cuadrado = CGRect(x: 246, y: 236, width: 380, height: 380)
    c.addPath(CGPath(roundedRect: cuadrado, cornerWidth: 84, cornerHeight: 84, transform: nil))
    c.setStrokeColor(NSColor.white.cgColor); c.setLineWidth(60); c.strokePath()
    // El «²».
    let base = NSFont.systemFont(ofSize: 220, weight: .bold)
    let fuente = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: 220) ?? base
    let dos = NSAttributedString(string: "2", attributes: [.font: fuente, .foregroundColor: NSColor.white])
    dos.draw(at: CGPoint(x: 648, y: 560))
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let salida = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".", isDirectory: true)
let set = salida.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for (n, l) in [(16, 16), (16, 32), (32, 32), (32, 64), (128, 128), (128, 256), (256, 256), (256, 512), (512, 512), (512, 1024)] {
    let nombre = l == n ? "icon_\(n)x\(n).png" : "icon_\(n)x\(n)@2x.png"
    try! dibujar(CGFloat(l)).representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(nombre))
}
try! dibujar(1024).representation(using: .png, properties: [:])!.write(to: salida.appendingPathComponent("icono-1024.png"))
