// Junta varias capturas del panel en una sola imagen sobre fondo oscuro, alineadas arriba.
// Uso: swift assets/montaje.swift <salida.png> <captura1.png> <captura2.png> ...
import AppKit

let a = CommandLine.arguments
let fotos = a.dropFirst(2).map { NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: $0)))! }
let margen = 120, hueco = 80
let ancho = fotos.map(\.pixelsWide).reduce(0, +) + hueco * (fotos.count - 1) + margen * 2
let alto = fotos.map(\.pixelsHigh).max()! + margen * 2
let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: ancho, pixelsHigh: alto, bitsPerSample: 8, samplesPerPixel: 4,
                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
NSColor(red: 0.075, green: 0.078, blue: 0.09, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: ancho, height: alto).fill()
let azul = NSColor(red: 0.36, green: 0.58, blue: 1.0, alpha: 1)
let c = NSPoint(x: Double(ancho) / 2, y: Double(alto) * 0.6)
NSGradient(colors: [azul.withAlphaComponent(0.18), azul.withAlphaComponent(0)])!.draw(fromCenter: c, radius: 0, toCenter: c, radius: Double(ancho) * 0.5, options: [])
var x = margen
for f in fotos {
    let marco = NSRect(x: x, y: alto - margen - f.pixelsHigh, width: f.pixelsWide, height: f.pixelsHigh)
    // Las capturas traen las esquinas en blanco: se recortan con la misma curva que el panel.
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: marco.insetBy(dx: 2, dy: 2), xRadius: 42, yRadius: 42).addClip()
    f.draw(in: marco)
    NSGraphicsContext.restoreGraphicsState()
    x += f.pixelsWide + hueco
}
NSGraphicsContext.restoreGraphicsState()
try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[1]))
print("ok", ancho, "x", alto)
