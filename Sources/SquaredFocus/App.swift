import Nucleo
import ServiceManagement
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
        let editar = NSMenu(title: String(localized: "Edición"))
        editar.addItem(withTitle: String(localized: "Deshacer"), action: Selector(("undo:")), keyEquivalent: "z")
        editar.addItem(withTitle: String(localized: "Cortar"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editar.addItem(withTitle: String(localized: "Copiar"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editar.addItem(withTitle: String(localized: "Pegar"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editar.addItem(withTitle: String(localized: "Seleccionar todo"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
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

/// Que la app se abra sola al iniciar sesión en el Mac.
enum Inicio {
    static var activo: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { try? newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
    }
    /// «SquaredFocus --abrir-al-iniciar» lo activa y termina. Lo usa el instalador.
    static func atender() {
        guard CommandLine.arguments.contains("--abrir-al-iniciar") else { return }
        do { try SMAppService.mainApp.register() } catch { print("No se ha podido:", error.localizedDescription) }
        print("abrir al iniciar sesión:", activo ? "activado" : "estado \(SMAppService.mainApp.status.rawValue)")
        exit(activo ? 0 : 1)
    }
}

@MainActor
final class Delegado: NSObject, NSApplicationDelegate {
    let estado: Estado
    private(set) var panel: ControladorPanel?
    private(set) var pantallaAviso: PantallaAviso?
    private var cerrando = false
    private var ido = false

    override init() {
        // Dos copias abiertas a la vez escribirían en los mismos datos. Se mira antes de leerlos.
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
            exit(0)
        }
        Inicio.atender()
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
        #if DEBUG
        // En las pruebas solo se puede ocultar la app que se indique en SF_BLOQUEO, y ninguna más.
        let bloqueo = Bloqueo(alcance: { entorno["SF_DATOS"] == nil || $0 == entorno["SF_BLOQUEO"] })
        // En las pruebas, un No molestar de mentira: el de este Mac solo se toca con SF_SILENCIO=1.
        if entorno["SF_DATOS"] != nil, entorno["SF_SILENCIO"] == nil {
            var modo = ""
            estado = Estado(carpeta: carpeta, reloj: reloj, ordenar: { o in
                let antes = modo
                if o == "poner" { modo = "No molestar" } else if o != "estado" { modo = "" }
                return "\(antes)|\(modo)"
            }, buscarAtajo: { entorno["SF_SIN_ATAJO"] == nil }, bloqueo: bloqueo)
        } else { estado = Estado(carpeta: carpeta, reloj: reloj, bloqueo: bloqueo) }
        #else
        estado = Estado(carpeta: carpeta, reloj: reloj)
        #endif
        super.init()
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        let p = ControladorPanel(estado: estado)
        panel = p
        pantallaAviso = PantallaAviso(estado: estado)
        #if DEBUG
        Ensayo.lanzar(estado, p)
        #endif
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Al apagar, reiniciar o cerrar sesión en el Mac no se estorba: se guarda y se recupera al volver.
        var apagandoMac = NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason)) != nil
        #if DEBUG
        if ProcessInfo.processInfo.environment["SF_APAGAR"] != nil { apagandoMac = true }
        #endif
        let apagando = apagandoMac
        if estado.activa != nil {
            guard apagando else {
                estado.avisarDeQueSigue()
                if panel?.abierto == false { panel?.abrir() } // el aviso se lee en el panel
                return .terminateCancel
            }
            estado.guardarAntesDeSalir()
        }
        guard estado.silencio.pendiente, !cerrando else { return .terminateNow }
        // Si la app ha puesto No molestar, se quita antes de irse.
        cerrando = true
        Task { await estado.silencio.terminar(); irse(apagando) }
        // Como mucho cinco segundos: si no da tiempo, se quita al volver a abrir.
        let limite = Timer(timeInterval: 5, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.irse(apagando) } }
        RunLoop.main.add(limite, forMode: .common)
        // Solo al apagar se hace esperar a macOS: cancelar ahí pararía el apagado del Mac.
        return apagando ? .terminateLater : .terminateCancel
    }

    private func irse(_ apagando: Bool) {
        guard !ido else { return }
        ido = true
        if apagando { NSApp.reply(toApplicationShouldTerminate: true) } else { NSApp.terminate(nil) }
    }

    func applicationWillTerminate(_ n: Notification) { estado.guardarAntesDeSalir() }
}
