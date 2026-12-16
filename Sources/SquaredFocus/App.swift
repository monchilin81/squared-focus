import Nucleo
import SwiftUI

@main
enum Arranque {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegado = Delegado()
        app.delegate = delegado
        app.setActivationPolicy(.accessory)
        app.mainMenu = menu()
        withExtendedLifetime(delegado) { app.run() }
    }

    /// No se ve, pero sin él no funcionan copiar, pegar y deshacer en los campos de texto.
    @MainActor private static func menu() -> NSMenu {
        let editar = NSMenu(title: "Edición")
        editar.addItem(withTitle: "Deshacer", action: Selector(("undo:")), keyEquivalent: "z")
        editar.addItem(withTitle: "Cortar", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editar.addItem(withTitle: "Copiar", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editar.addItem(withTitle: "Pegar", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editar.addItem(withTitle: "Seleccionar todo", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let principal = NSMenu()
        principal.addItem(NSMenuItem())
        let item = NSMenuItem(); item.submenu = editar
        principal.addItem(item)
        return principal
    }
}

enum Presencia {
    /// Mac desbloqueado y pantalla encendida. Con la tapa cerrada, macOS puede despertarse solo un momento.
    static func hayAlguien() -> Bool {
        let sesion = CGSessionCopyCurrentDictionary() as? [String: Any]
        let bloqueado = sesion?["CGSSessionScreenIsLocked"] as? Bool ?? false
        return !bloqueado && CGDisplayIsAsleep(CGMainDisplayID()) == 0
    }
}

@MainActor
final class Delegado: NSObject, NSApplicationDelegate {
    let estado: Estado
    private(set) var panel: ControladorPanel?

    override init() {
        // Dos copias abiertas a la vez escribirían en los mismos datos. Se mira antes de leerlos.
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
            exit(0)
        }
        var carpeta = URL.applicationSupportDirectory.appendingPathComponent("Squared Focus", isDirectory: true)
        var reloj: () -> Date = Date.init
        #if DEBUG
        // Solo para pruebas: otra carpeta de datos y el tiempo acelerado.
        let entorno = ProcessInfo.processInfo.environment
        if let ruta = entorno["SF_DATOS"] { carpeta = URL(fileURLWithPath: ruta, isDirectory: true) }
        if let x = entorno["SF_VELOCIDAD"].flatMap(Double.init) {
            let base = Date()
            reloj = { base + Date().timeIntervalSince(base) * x }
        }
        #endif
        estado = Estado(carpeta: carpeta, reloj: reloj)
        super.init()
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        let p = ControladorPanel(estado: estado)
        panel = p
        #if DEBUG
        Ensayo.lanzar(estado, p)
        #endif
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard estado.activa != nil else { return .terminateNow }
        // Al apagar, reiniciar o cerrar sesión en el Mac no se estorba: se guarda y se recupera al volver.
        let motivo = NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason))
        if motivo != nil { return .terminateNow }
        estado.avisarDeQueSigue()
        if panel?.abierto == false { panel?.abrir() } // el aviso se lee en el panel
        return .terminateCancel
    }

    func applicationWillTerminate(_ n: Notification) { estado.guardarAntesDeSalir() }
}
