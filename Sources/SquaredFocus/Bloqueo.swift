import AppKit
import Nucleo
import Observation

/// Durante la sesión, las apps elegidas se ocultan y, si intentas usar una, la pantalla de aviso se pone encima.
/// Nunca se cierran: así no se corta nada que tengan a medias (una llamada, un envío, algo sin guardar).
/// También tapa el Centro de notificaciones si se abre: con No molestar los avisos no salen, pero macOS los guarda ahí.
@MainActor @Observable
final class Bloqueo {
    struct Aviso: Equatable { var id: String; var nombre: String }
    /// La app bloqueada que se acaba de intentar usar. Mientras haya algo aquí, la pantalla de aviso está puesta.
    private(set) var aviso: Aviso?

    @ObservationIgnored var alIntentar: (String) -> Void = { _ in }
    @ObservationIgnored private var bloqueadas: Set<String> = []
    @ObservationIgnored private var taparCentro = false
    static let centro = "com.apple.notificationcenterui"
    @ObservationIgnored private var observadores: [NSObjectProtocol] = []
    @ObservationIgnored private var vigilancia: Task<Void, Never>?
    /// La app en la que estabas, para volver a ella.
    @ObservationIgnored private(set) var anterior: NSRunningApplication?
    /// En las pruebas limita qué apps se pueden tocar de verdad.
    @ObservationIgnored private let alcance: (String) -> Bool

    init(alcance: @escaping (String) -> Bool = { _ in true }) { self.alcance = alcance }

    /// Con un conjunto vacío y sin notificaciones se desbloquea todo. Se puede llamar tantas veces como se quiera.
    func pedir(_ ids: Set<String>, notificaciones: Bool = false) {
        let ids = ids.filter { Bloqueables.sePuede($0) && alcance($0) }
        guard ids != bloqueadas || notificaciones != taparCentro else { return }
        bloqueadas = ids; taparCentro = notificaciones
        vigilancia?.cancel(); vigilancia = nil
        let centro = NSWorkspace.shared.notificationCenter
        observadores.forEach(centro.removeObserver); observadores = []
        aviso = nil; anterior = nil
        guard !ids.isEmpty || notificaciones else { return }
        if let a = NSWorkspace.shared.frontmostApplication { recordar(a) }
        observar(NSWorkspace.willLaunchApplicationNotification) { $0.intento($1) }
        observar(NSWorkspace.didLaunchApplicationNotification) { $0.ocultar($1) }
        observar(NSWorkspace.didActivateApplicationNotification) { $0.activada($1) }
        observar(NSWorkspace.didUnhideApplicationNotification) { $0.activada($1) }
        for a in NSWorkspace.shared.runningApplications where bloqueada(a) { a.hide() }
        // Por si una app se pone delante sin que macOS lo avise (pasa con algunas al arrancar),
        // y para el Centro de notificaciones, que no avisa al abrirse.
        vigilancia = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(300))
                guard let self else { return }
                if let a = NSWorkspace.shared.frontmostApplication, self.bloqueada(a) { self.intento(a) }
                if self.taparCentro, Self.centroAbierto() { self.intentoCentro() }
            }
        }
    }

    func volver() {
        aviso = nil
        anterior?.activate()
    }

    private func observar(_ n: Notification.Name, _ hacer: @escaping @MainActor (Bloqueo, NSRunningApplication) -> Void) {
        observadores.append(NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] n in
            guard let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            MainActor.assumeIsolated { if let self { hacer(self, a) } }
        })
    }

    private func bloqueada(_ a: NSRunningApplication) -> Bool { a.bundleIdentifier.map(bloqueadas.contains) ?? false }
    private func recordar(_ a: NSRunningApplication) { if !bloqueada(a), a != .current { anterior = a } }

    /// La pantalla de aviso se pone encima y la app se esconde detrás. Abrirla la primera vez llega antes de que enseñe nada.
    private func intento(_ a: NSRunningApplication) {
        guard bloqueada(a), let id = a.bundleIdentifier else { return }
        if aviso?.id != id { alIntentar(id) }
        guard bloqueada(a) else { return } // la sesión puede haber acabado justo ahora
        aviso = Aviso(id: id, nombre: a.localizedName ?? String(localized: "Esta app"))
        a.hide()
    }

    private func intentoCentro() {
        guard aviso?.id != Self.centro else { return }
        alIntentar(Self.centro)
        guard taparCentro else { return }
        aviso = Aviso(id: Self.centro, nombre: String(localized: "el Centro de notificaciones"))
    }

    /// Al abrirlo, macOS enseña una ventana suya del tamaño de la pantalla. Solo se mira de quién es, su capa y su tamaño:
    /// nunca su título ni lo que pone.
    static func centroAbierto() -> Bool {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: centro).first?.processIdentifier,
              let ventanas = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return ventanas.contains { w in
            guard (w[kCGWindowOwnerPID as String] as? Int32) == pid, (w[kCGWindowLayer as String] as? Int ?? 0) > 0,
                  let b = w[kCGWindowBounds as String] as? [String: Any], let alto = b["Height"] as? Double else { return false }
            return alto >= 300
        }
    }

    private func ocultar(_ a: NSRunningApplication) { if bloqueada(a) { a.hide() } }

    private func activada(_ a: NSRunningApplication) {
        guard bloqueada(a) else { return recordar(a) }
        intento(a)
    }
}
