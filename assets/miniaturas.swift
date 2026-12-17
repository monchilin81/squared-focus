// Miniaturas de 1600x700 para el portfolio, con el estilo de las demás (fondo oscuro, brillo de color, icono, nombre y frase).
// Uso: swift assets/miniaturas.swift assets/icono-1024.png <carpeta-salida> (icono-1024.png sale de AppIcon.icon con ictool, ver CLAUDE.md)
import AppKit

let args = CommandLine.arguments
let icono = NSImage(contentsOfFile: args[1])!
let salida = URL(fileURLWithPath: args[2])
let azul = NSColor(red: 0.36, green: 0.58, blue: 1.0, alpha: 1)
let blanco = NSColor(white: 0.96, alpha: 1)
let gris = NSColor(white: 0.55, alpha: 1)

func fuente(_ t: CGFloat, _ w: NSFont.Weight) -> NSFont { NSFont.systemFont(ofSize: t, weight: w) }
func texto(_ s: String, _ f: NSFont, _ c: NSColor, _ x: CGFloat, _ y: CGFloat, tracking: CGFloat = 0) {
    NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: c, .kern: tracking]).draw(at: NSPoint(x: x, y: y))
}

func lienzo(_ nombre: String, _ dibujo: () -> Void) {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1600, pixelsHigh: 700, bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    NSColor(red: 0.075, green: 0.078, blue: 0.09, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: 1600, height: 700).fill()
    // Brillo azul arriba a la izquierda y uno muy suave abajo a la derecha.
    for (c, centro, radio, a) in [(azul, NSPoint(x: 220, y: 560), 620.0, 0.30), (azul, NSPoint(x: 1380, y: 80), 520.0, 0.08)] {
        NSGradient(colors: [c.withAlphaComponent(a), c.withAlphaComponent(0)])!
            .draw(fromCenter: centro, radius: 0, toCenter: centro, radius: radio, options: [])
    }
    dibujo()
    NSGraphicsContext.restoreGraphicsState()
    try! r.representation(using: .jpeg, properties: [.compressionFactor: 0.9])!.write(to: salida.appendingPathComponent(nombre))
}

// Normal: icono grande, nombre y la frase en dos líneas.
lienzo("thumb.jpg") {
    icono.draw(in: NSRect(x: 110, y: 205, width: 290, height: 290))
    texto("MACOS · FREE · OPEN SOURCE", NSFont.monospacedSystemFont(ofSize: 26, weight: .medium), gris, 452, 470, tracking: 3)
    texto("Squared Focus", fuente(132, .bold), blanco, 444, 300, tracking: -4)
    texto("Block distracting apps,", fuente(46, .semibold), blanco, 452, 232, tracking: -0.5)
    texto("focus squared.", fuente(46, .semibold), azul, 452, 172, tracking: -0.5)
}

// Al pasar el ratón: la frase en grande.
lienzo("thumb-hover.jpg") {
    icono.draw(in: NSRect(x: 112, y: 550, width: 76, height: 76))
    texto("Squared Focus", fuente(40, .semibold), blanco, 206, 566, tracking: -0.5)
    texto("Block distracting apps,", fuente(118, .bold), blanco, 104, 330, tracking: -4)
    texto("focus squared.", fuente(118, .bold), azul, 104, 190, tracking: -4)
    texto("for your Mac", NSFont.monospacedSystemFont(ofSize: 28, weight: .regular), gris, 112, 96)
}
print("ok")
