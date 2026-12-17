import AppKit
import Nucleo
import SwiftUI

enum Paleta {
    static let nombres = ["azul", "verde", "naranja", "morado", "rojo", "turquesa", "rosa", "amarillo", "marron", "gris"]
    /// El nombre que se enseña en el menú, en el idioma de la app. Los de `nombres` son fijos porque se guardan.
    static func nombreVisible(_ c: String) -> String {
        switch c {
        case "azul": String(localized: "Azul")
        case "verde": String(localized: "Verde")
        case "naranja": String(localized: "Naranja")
        case "morado": String(localized: "Morado")
        case "rojo": String(localized: "Rojo")
        case "turquesa": String(localized: "Turquesa")
        case "rosa": String(localized: "Rosa")
        case "amarillo": String(localized: "Amarillo")
        case "marron": String(localized: "Marrón")
        case "gris": String(localized: "Gris")
        default: c.capitalized
        }
    }
    static func color(_ n: String) -> Color {
        switch n {
        case "verde": .green
        case "naranja": .orange
        case "morado": .purple
        case "rojo": .red
        case "turquesa": .teal
        case "rosa": .pink
        case "amarillo": .yellow
        case "marron": .brown
        case "gris": .gray
        default: .blue
        }
    }
}

/// Lo que se ve en la barra de menús. Se dibuja como una sola imagen de ancho fijo:
/// así no se mueve al cambiar los números. En marcha solo se ve el tiempo; el símbolo queda para el reposo y la pausa.
struct Barra: Equatable {
    var simbolo: String
    var texto: String
    /// Texto que reserva el ancho. Con un mensaje, es el propio mensaje.
    var molde: String

    static let reposo = Barra(simbolo: "square.inset.filled", texto: "", molde: "")

    init(simbolo: String, texto: String, molde: String) { self.simbolo = simbolo; self.texto = texto; self.molde = molde }

    @MainActor init(_ e: Estado) {
        let s = e.activa
        let simbolo = s?.enPausa == true || s?.suspendida == true ? "pause.fill" : ""
        if let m = e.mensaje {
            self.init(simbolo: simbolo, texto: m, molde: m)
        } else if let s {
            let reloj = Formato.relojSesion(s, e.ahora)
            let horas = reloj.count { $0 == ":" } == 2
            self.init(simbolo: simbolo, texto: reloj, molde: (reloj.hasPrefix("+") ? "+" : "") + (horas ? "0:00:00" : "00:00"))
        } else { self = .reposo }
    }

    static var fuente: NSFont { NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular) }
    static let anchoIcono: CGFloat = 18

    var ancho: CGFloat {
        molde.isEmpty ? Self.anchoIcono : sangria + ceil((molde as NSString).size(withAttributes: [.font: Self.fuente]).width)
    }
    private var sangria: CGFloat { simbolo.isEmpty ? 0 : Self.anchoIcono + 5 }

    var imagen: NSImage {
        let alto: CGFloat = 18
        let i = NSImage(size: NSSize(width: ancho, height: alto), flipped: false) { _ in
            let conf = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
            if !simbolo.isEmpty, let s = NSImage(systemSymbolName: simbolo, accessibilityDescription: nil)?.withSymbolConfiguration(conf) {
                s.draw(at: NSPoint(x: (Self.anchoIcono - s.size.width) / 2, y: (alto - s.size.height) / 2),
                       from: .zero, operation: .sourceOver, fraction: 1)
            }
            let t = texto as NSString
            let attr: [NSAttributedString.Key: Any] = [.font: Self.fuente, .foregroundColor: NSColor.black]
            t.draw(at: NSPoint(x: sangria, y: (alto - t.size(withAttributes: attr).height) / 2), withAttributes: attr)
            return true
        }
        i.isTemplate = true // macOS lo pinta claro u oscuro según la barra
        return i
    }
}
