import Foundation
import Testing
@testable import Nucleo

@Suite struct BloqueablesTests {
    private func app(_ dir: URL, _ nombre: String, _ id: String, fondo: Bool = false) throws {
        let c = dir.appendingPathComponent("\(nombre).app/Contents")
        try FileManager.default.createDirectory(at: c, withIntermediateDirectories: true)
        let info: [String: Any] = ["CFBundleIdentifier": id, "CFBundlePackageType": "APPL", "LSBackgroundOnly": fondo]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: c.appendingPathComponent("Info.plist"))
    }

    @Test func buscaTambienEnSubcarpetasYDejaFueraLoDelSistema() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("apps-\(UUID())")
        defer { try? FileManager.default.removeItem(at: dir) }
        try app(dir, "Zeta", "x.zeta"); try app(dir, "Álbum", "x.album")
        try app(dir.appendingPathComponent("Juegos"), "Ajedrez", "x.ajedrez")
        try app(dir, "Finder", "com.apple.finder"); try app(dir, "Agente", "x.agente", fondo: true)
        try app(dir.appendingPathComponent("Copia"), "Zeta", "x.zeta")
        let r = Bloqueables.buscar(en: [dir, URL(fileURLWithPath: "/no/existe")])
        #expect(r.map(\.id) == ["x.ajedrez", "x.album", "x.zeta"])
    }
    @Test func lasIntocablesNuncaSonSugeridas() {
        #expect(Bloqueables.sugeridas.allSatisfy(Bloqueables.sePuede))
        #expect(!Bloqueables.sePuede("com.squaredfocus.app")); #expect(!Bloqueables.sePuede("com.apple.systempreferences"))
    }
    @Test func laConfiguracionDeAntesSeLeeYNoTieneAppsElegidas() throws {
        let viejo = Data(#"{"modo":"cronometro","minutos":45,"bloqueo":false,"silencio":true}"#.utf8)
        var c = try JSONDecoder().decode(Configuracion.self, from: viejo)
        #expect(c.bloqueadas == nil)
        c.bloqueadas = []
        #expect(try JSONDecoder().decode(Configuracion.self, from: JSONEncoder().encode(c)).bloqueadas == [])
    }
}
