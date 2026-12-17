import AppKit
import Nucleo
import SwiftUI

/// La pantalla que tapa todos los monitores al abrir una app bloqueada.
/// Se va con su botón, con Escape, o sola si la sesión acaba o entra en pausa.
@MainActor
final class PantallaAviso {
    private let estado: Estado
    private(set) var ventanas: [NSPanel] = []
    private var enfoque: Timer?

    init(estado: Estado) {
        self.estado = estado
        vigilar()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self, !self.ventanas.isEmpty { self.quitar(); self.poner() } }
        }
    }

    private func vigilar() {
        let hay = withObservationTracking { estado.bloqueo.aviso != nil } onChange: { [weak self] in
            Task { @MainActor in self?.vigilar() }
        }
        if hay, ventanas.isEmpty { poner() } else if !hay { quitar() }
    }

    private func poner() {
        ventanas = NSScreen.screens.map { ventana($0.frame) }
        ventanas.forEach { $0.orderFrontRegardless() }
        enfocar()
        // La app bloqueada se lleva el teclado al abrirse: se recupera para que Escape funcione siempre.
        let t = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.enfocar() } }
        RunLoop.main.add(t, forMode: .common)
        enfoque = t
    }

    private func enfocar() { if !ventanas.contains(where: \.isKeyWindow) { ventanas.first?.makeKey() } }

    private func quitar() {
        enfoque?.invalidate(); enfoque = nil
        ventanas.forEach { $0.orderOut(nil) }
        ventanas = []
    }

    func ventana(_ marco: NSRect) -> NSPanel {
        let p = PanelConTeclado(contentRect: marco, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.level = .screenSaver; p.isReleasedWhenClosed = false; p.animationBehavior = .none
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        p.alCancelar = { [weak self] in self?.estado.bloqueo.volver() }
        let cristal = NSVisualEffectView()
        cristal.material = .fullScreenUI; cristal.blendingMode = .behindWindow; cristal.state = .active
        let vista = NSHostingView(rootView: AvisoView(estado: estado))
        vista.sizingOptions = []
        vista.autoresizingMask = [.width, .height]
        p.contentView = cristal
        vista.frame = cristal.bounds
        cristal.addSubview(vista)
        p.setFrame(marco, display: true)
        return p
    }
}

struct AvisoView: View {
    let estado: Estado
    var body: some View {
        ZStack {
            // Sobre el desenfoque, una capa que no deja distinguir lo de detrás.
            Color(nsColor: .windowBackgroundColor).opacity(0.65)
            if let s = estado.activa {
                VStack(spacing: 14) {
                    HStack(spacing: 9) {
                        Circle().fill(Paleta.color(estado.etiqueta(s.etiqueta)?.color ?? "azul").gradient).frame(width: 12, height: 12)
                        Text(estado.nombre(s.etiqueta)).font(.system(size: 17, weight: .semibold))
                    }
                    Text(Formato.relojSesion(s, estado.ahora)).font(.system(size: 84, weight: .semibold, design: .rounded)).monospacedDigit()
                    VStack(spacing: 4) {
                        Text("Tienes una sesión activa").font(.system(size: 22, weight: .semibold))
                        Text(estado.bloqueo.aviso?.id == Bloqueo.centro ? String(localized: "Las notificaciones se quedan ocultas mientras estudias. Vuelve a tu tarea.") : String(localized: "Has bloqueado \(estado.bloqueo.aviso?.nombre ?? String(localized: "esta app")) mientras estudias. Vuelve a tu tarea."))
                            .font(.system(size: 15)).foregroundStyle(.secondary)
                    }
                    Button("Volver a mi tarea") { estado.bloqueo.volver() }
                        .buttonStyle(BotonCapsula(principal: true)).frame(width: 220).padding(.top, 10)
                }
                .multilineTextAlignment(.center).padding(40)
            }
        }
        .ignoresSafeArea()
    }
}
