import Foundation
import Testing
@testable import Nucleo

/// Un Mac de mentira: guarda qué modo hay puesto y puede fallar.
@MainActor private final class MacFalso {
    var modo = "", fallos = 0, ordenes: [String] = []
    func orden(_ o: String) async -> String? {
        ordenes.append(o)
        try? await Task.sleep(for: .milliseconds(5))
        if fallos > 0 { fallos -= 1; return nil }
        let antes = modo
        if o == "poner", modo.isEmpty { modo = "No molestar" }
        if o == "desactivar-a" || o == "quitar-a|\(modo)" { modo = "" }
        return "\(antes)|\(modo)"
    }
}

@MainActor @Suite struct SilencioTests {
    private let carpeta: URL
    private let mac = MacFalso()
    init() throws {
        carpeta = FileManager.default.temporaryDirectory.appendingPathComponent("sil-\(UUID())")
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
    }
    private func nuevo() -> Silencio { Silencio(carpeta: carpeta, espera: .milliseconds(1)) { [mac] in await mac.orden($0) } }
    private func quieto(_ s: Silencio) async { for _ in 0..<60 { try? await Task.sleep(for: .milliseconds(5)) } }

    @Test func poneYQuita() async {
        let s = nuevo(); s.pedir(true); await quieto(s)
        #expect(s.situacion == .puesto); #expect(mac.modo == "No molestar")
        s.pedir(false); await quieto(s)
        #expect(s.situacion == .quitado); #expect(mac.modo.isEmpty); #expect(!s.pendiente)
        #expect(mac.ordenes == ["poner", "quitar-a|No molestar"]) // una ejecución por cambio
    }
    @Test func noTocaUnModoQueYaEstaba() async {
        mac.modo = "Trabajo"
        let s = nuevo(); s.pedir(true); await quieto(s); #expect(s.situacion == .ajeno("Trabajo"))
        s.pedir(false); await quieto(s)
        #expect(mac.modo == "Trabajo"); #expect(mac.ordenes == ["poner"]); #expect(s.situacion == .quitado)
    }
    @Test func siCambiasDeModoAMitadNoTeLoQuita() async {
        let s = nuevo(); s.pedir(true); await quieto(s)
        mac.modo = "Sueño"; s.pedir(false); await quieto(s)
        #expect(mac.modo == "Sueño"); #expect(!s.pendiente)
    }
    @Test func pausarYSeguirMuyRapidoAcabaBien() async {
        let s = nuevo(); for x in [true, false, true, false, true] { s.pedir(x) }
        await quieto(s); #expect(mac.modo == "No molestar")
        s.pedir(true); s.pedir(false); await quieto(s); #expect(mac.modo.isEmpty)
    }
    @Test func trasUnCierreBruscoSeQuitaAlAbrir() async {
        let s = nuevo(); s.pedir(true); await quieto(s)
        let otra = nuevo(); otra.arrancar(); await quieto(otra)
        #expect(mac.modo.isEmpty); #expect(!otra.pendiente)
    }
    @Test func trasUnCierreBruscoConSesionSigueSilenciado() async {
        let s = nuevo(); s.pedir(true); await quieto(s)
        let otra = nuevo(); otra.arrancar(); otra.pedir(true); await quieto(otra)
        #expect(mac.modo == "No molestar"); #expect(otra.situacion == .puesto)
        await otra.terminar(); #expect(mac.modo.isEmpty)
    }
    @Test func siNoSePuedePonerAvisaYNoInsiste() async {
        mac.fallos = 100
        var avisos: [Silencio.Fallo] = []
        let s = nuevo(); s.alFallar = { avisos.append($0) }
        s.pedir(true); await quieto(s)
        #expect(s.situacion == .fallo); #expect(avisos == [.alPoner]); #expect(mac.ordenes == ["poner", "estado"]); #expect(!s.pendiente)
    }
    @Test func siSeCierraMientrasLoPoneSeQuitaAlAbrir() async throws {
        mac.modo = "No molestar"
        try Data().write(to: carpeta.appendingPathComponent("silencio-puesto"))
        let s = nuevo(); s.arrancar(); await quieto(s); #expect(mac.modo.isEmpty); #expect(!s.pendiente)
    }
    @Test func siNoContestaPeroLoHaPuestoSigueSiendoNuestro() async {
        mac.fallos = 1; mac.modo = "No molestar"
        let s = nuevo(); s.pedir(true); await quieto(s); #expect(s.situacion == .puesto)
        s.pedir(false); await quieto(s); #expect(mac.modo.isEmpty)
    }
    @Test func siNoSePuedeQuitarReintentaYNoLoOlvida() async {
        let s = nuevo(); s.pedir(true); await quieto(s)
        var avisos: [Silencio.Fallo] = []; s.alFallar = { avisos.append($0) }
        mac.fallos = 2; s.pedir(false); await quieto(s); #expect(mac.modo.isEmpty); #expect(avisos.isEmpty)
        s.pedir(true); await quieto(s)
        mac.fallos = 100; s.pedir(false); await quieto(s); #expect(avisos == [.alQuitar]); #expect(s.pendiente)
        mac.fallos = 0; let otra = nuevo(); otra.arrancar(); await quieto(otra); #expect(mac.modo.isEmpty)
    }
}
