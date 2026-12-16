import Foundation
import Observation

/// Pone y quita No molestar. Dos garantías: no quita un modo que ya estuviera puesto,
/// y lo que ha puesto la app siempre se acaba quitando, aunque la app falle a medias.
@MainActor @Observable
public final class Silencio {
    public enum Situacion: Equatable, Sendable {
        case quitado, puesto
        /// Ya había un modo de concentración: sirve igual, pero no es nuestro y no se toca.
        case ajeno(String)
        case fallo
    }
    public enum Fallo: Sendable { case alPoner, alQuitar }

    public private(set) var situacion = Situacion.quitado
    @ObservationIgnored public var alFallar: (Fallo) -> Void = { _ in }
    /// Envía una orden al atajo. Responde «modo que había|modo que queda», o nil si no ha funcionado.
    /// Cada cambio se hace en una sola ejecución: macOS enseña un icono azul en la barra por cada una.
    @ObservationIgnored private let ejecutar: (String) async -> String?
    /// Existe mientras haya un silencio puesto por la app. Dentro, el nombre del modo.
    @ObservationIgnored private let marca: URL
    @ObservationIgnored private let espera: Duration
    @ObservationIgnored private var deseado = false
    @ObservationIgnored private var hecho = false
    @ObservationIgnored private var tarea: Task<Void, Never>?

    public init(carpeta: URL, espera: Duration = .seconds(2), ejecutar: @escaping (String) async -> String?) {
        marca = carpeta.appendingPathComponent("silencio-puesto")
        self.espera = espera; self.ejecutar = ejecutar
    }

    /// Al abrir la app, antes que nada: limpia lo que quedara puesto de un cierre brusco.
    public func arrancar() {
        guard tarea == nil, nombreMarcado != nil else { return }
        tarea = Task { await quitar(); await ponerseAlDia(); tarea = nil }
    }

    /// Se puede llamar tantas veces como se quiera: si hay una orden en marcha, al acabar se pone al día.
    public func pedir(_ si: Bool) { deseado = si; seguir() }

    /// Si hay que esperar antes de cerrar la app.
    public var pendiente: Bool { tarea != nil || nombreMarcado != nil }
    public func terminar() async { pedir(false); await tarea?.value }

    private func seguir() {
        guard tarea == nil, hecho != deseado else { return }
        tarea = Task { await ponerseAlDia(); tarea = nil }
    }
    private func ponerseAlDia() async { while hecho != deseado { if deseado { await poner() } else { await quitar() } } }

    private var nombreMarcado: String? { try? String(contentsOf: marca, encoding: .utf8) }
    private func marcar(_ modo: String) { try? Data(modo.utf8).write(to: marca, options: .atomic) }
    private func desmarcar() { try? FileManager.default.removeItem(at: marca) }

    private func pedirAlAtajo(_ orden: String) async -> (antes: String, queda: String)? {
        guard let p = await ejecutar(orden)?.split(separator: "|", omittingEmptySubsequences: false), p.count == 2 else { return nil }
        return (String(p[0]), String(p[1]))
    }

    private func poner() async {
        hecho = true
        let previo = nombreMarcado
        if previo == nil { marcar("") } // antes de tocar nada, por si la app se cierra a medias
        // «poner» no cambia nada si ya hay un modo. Si no contesta, se mira cómo ha quedado.
        var r = await pedirAlAtajo("poner")
        if r == nil { r = await pedirAlAtajo("estado").map { ("", $0.queda) } }
        if let r, !r.antes.isEmpty, r.antes != previo {
            desmarcar(); situacion = .ajeno(r.antes)
        } else if let r, !r.queda.isEmpty {
            marcar(r.queda); situacion = .puesto
        } else {
            if r != nil || previo == nil { desmarcar() }
            situacion = .fallo
            alFallar(.alPoner)
        }
    }

    private func quitar() async {
        hecho = false
        guard let nuestro = nombreMarcado else { situacion = .quitado; return }
        for intento in 0..<3 {
            if intento > 0 { try? await Task.sleep(for: espera) }
            // «quitar» solo actúa si el modo puesto es el nuestro. Sin nombre, la app se cerró justo mientras lo ponía.
            guard let r = await pedirAlAtajo(nuestro.isEmpty ? "desactivar-a" : "quitar-a|\(nuestro)") else { continue }
            if r.queda.isEmpty || (!nuestro.isEmpty && r.queda != nuestro) { desmarcar(); situacion = .quitado; return }
        }
        situacion = .fallo
        alFallar(.alQuitar)
    }
}
