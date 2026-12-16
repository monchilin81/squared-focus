import AppKit
import Nucleo

/// El atajo que activa No molestar. macOS no ofrece otra vía pública para una app.
enum Atajo {
    static let nombre = "Squared Focus Silencio v4"

    /// Lo que contesta el atajo («modo que había|modo que queda»), o nil si no funciona.
    static func ejecutar(_ orden: String) async -> String? {
        let dir = FileManager.default.temporaryDirectory, id = UUID().uuidString
        let entrada = dir.appendingPathComponent("sf-\(id).txt"), salida = dir.appendingPathComponent("sf-\(id)-salida.txt")
        defer { for f in [entrada, salida] { try? FileManager.default.removeItem(at: f) } }
        guard (try? Data(orden.utf8).write(to: entrada)) != nil else { return nil }
        // Sin --output-type: con public.utf8-plain-text, macOS 27.2.1 devuelve el texto vacío.
        guard await shortcuts(["run", nombre, "--input-path", entrada.path, "--output-path", salida.path]) != nil else { return nil }
        return ((try? String(contentsOf: salida, encoding: .utf8)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func instalado() async -> Bool {
        (await shortcuts(["list"]))?.split(separator: "\n").contains { $0 == nombre } ?? false
    }

    /// macOS enseña el atajo y solo hay que pulsar «Añadir».
    @MainActor static func instalar() {
        if let u = Bundle.main.url(forResource: nombre, withExtension: "shortcut") { NSWorkspace.shared.open(u) }
    }

    /// Lo que escribe la orden, o nil si falla o tarda más de 20 segundos.
    private static func shortcuts(_ argumentos: [String]) async -> String? {
        await withCheckedContinuation { c in
            let p = Process(), tubo = Pipe()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            p.arguments = argumentos
            p.standardOutput = tubo; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
            DispatchQueue.global().async {
                do { try p.run() } catch { return c.resume(returning: nil) }
                let limite = DispatchWorkItem { if p.isRunning { p.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + 20, execute: limite)
                let texto = String(decoding: tubo.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                p.waitUntilExit(); limite.cancel()
                c.resume(returning: p.terminationStatus == 0 ? texto : nil)
            }
        }
    }
}
