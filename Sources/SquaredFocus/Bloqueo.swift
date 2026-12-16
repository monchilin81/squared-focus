import AppKit
import Nucleo
import Observation

/// Cierra las apps elegidas durante la sesión. Siempre de forma normal, nunca forzada:
/// si una no se cierra (por ejemplo, porque pregunta si guardar), se oculta.
@MainActor @Observable
final class Bloqueo {
    struct Aviso: Equatable { var id: String; var nombre: String }
    /// La app bloqueada que se acaba de intentar abrir. Mientras haya algo aquí, la pantalla de aviso está puesta.
    private(set) var aviso: Aviso?

    @ObservationIgnored var alIntentar: (String) -> Void = { _ in }
    @ObservationIgnored private var bloqueadas: Set<String> = []
    @ObservationIgnored private var cerrando: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var observadores: [NSObjectProtocol] = []
    /// La app en la que estabas, para volver a ella.
    @ObservationIgnored private(set) var anterior: NSRunningApplication?
    /// En las pruebas limita qué apps se pueden tocar de verdad.
    @ObservationIgnored private let alcance: (String) -> Bool

    init(alcance: @escaping (String) -> Bool = { _ in true }) { self.alcance = alcance }

    /// Con un conjunto vacío se desbloquea todo. Se puede llamar tantas veces como se quiera.
    func pedir(_ ids: Set<String>) {
        let ids = ids.filter { Bloqueables.sePuede($0) && alcance($0) }
        guard ids != bloqueadas else { return }
        bloqueadas = ids
        cerrando.values.forEach { $0.cancel() }; cerrando = [:]
        let centro = NSWorkspace.shared.notificationCenter
        observadores.forEach(centro.removeObserver); observadores = []
        aviso = nil; anterior = nil
        guard !ids.isEmpty else { return }
        if let a = NSWorkspace.shared.frontmostApplication { recordar(a) }
        observar(NSWorkspace.willLaunchApplicationNotification) { $0.intento($1) }
        observar(NSWorkspace.didLaunchApplicationNotification) { $0.abierta($1) }
        observar(NSWorkspace.didActivateApplicationNotification) { $0.activada($1) }
        for a in NSWorkspace.shared.runningApplications where bloqueada(a) { cerrar(a, recienAbierta: false) }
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

    /// macOS avisa antes de que la app enseñe nada: la pantalla de aviso llega primero.
    private func intento(_ a: NSRunningApplication) {
        guard bloqueada(a), let id = a.bundleIdentifier else { return }
        if aviso?.id != id { alIntentar(id) }
        guard bloqueada(a) else { return } // la sesión puede haber acabado justo ahora
        aviso = Aviso(id: id, nombre: a.localizedName ?? "Esta app")
        cerrar(a, recienAbierta: true)
    }

    private func abierta(_ a: NSRunningApplication) {
        guard bloqueada(a) else { return }
        a.hide(); a.terminate()
        cerrar(a, recienAbierta: true)
    }

    private func activada(_ a: NSRunningApplication) {
        guard bloqueada(a), let id = a.bundleIdentifier else { return recordar(a) }
        // Si se está cerrando, puede que esté preguntando si guardar: se le deja.
        if cerrando[id] == nil { intento(a) }
    }

    private func cerrar(_ a: NSRunningApplication, recienAbierta: Bool) {
        guard let id = a.bundleIdentifier, cerrando[id] == nil else { return }
        if recienAbierta { a.hide() }
        a.terminate()
        cerrando[id] = Task { [weak self] in
            // Hasta 30 segundos para guardar. Si no estás con ella, a los 5 ya se oculta.
            for i in 1...300 {
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
                if a.isTerminated { break }
                // Una app que aún está arrancando puede no hacer caso a la primera petición.
                if recienAbierta, i % 10 == 0 { a.terminate() }
                if i >= 50, recienAbierta || !a.isActive { break }
            }
            if !a.isTerminated { a.hide() }
            self?.cerrando[id] = nil
        }
    }
}
