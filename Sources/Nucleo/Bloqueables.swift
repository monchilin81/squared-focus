import Foundation

/// Una app instalada que se puede elegir en la lista de bloqueo.
public struct AppInstalada: Identifiable, Hashable, Sendable {
    public let id: String
    public let nombre: String
    public let ruta: String
    public init(id: String, nombre: String, ruta: String) { self.id = id; self.nombre = nombre; self.ruta = ruta }
}

public enum Bloqueables {
    /// Marcadas de entrada la primera vez. Todo lo demás empieza permitido.
    public static let sugeridas: Set<String> = [
        "net.whatsapp.WhatsApp", "com.tdesktop.Telegram", "ru.keepcoder.Telegram", "com.hnc.Discord",
        "com.apple.mail", "ch.protonmail.desktop", "com.microsoft.Outlook", "com.apple.MobileSMS",
        "com.apple.FaceTime", "com.apple.mobilephone", "com.apple.TV", "com.apple.news", "com.apple.games",
    ]
    /// Sin estas el Mac no se puede usar bien: ni salen en la lista ni se bloquean nunca.
    private static let intocables: Set<String> = [
        "com.apple.finder", "com.apple.dock", "com.apple.systempreferences", "com.apple.ActivityMonitor",
        "com.apple.loginwindow", "com.apple.systemuiserver", "com.apple.controlcenter", "com.apple.Spotlight",
        "com.apple.shortcuts", "com.squaredfocus.app",
    ]
    public static func sePuede(_ id: String) -> Bool { !intocables.contains(id) }

    /// Las apps de estas carpetas y de sus subcarpetas directas, por orden alfabético y sin repetir.
    public static func buscar(en carpetas: [URL]) -> [AppInstalada] {
        let fm = FileManager.default
        func contenido(_ u: URL) -> [URL] {
            (try? fm.contentsOfDirectory(at: u, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        }
        var vistas: [String: AppInstalada] = [:]
        func mirar(_ u: URL) {
            guard let b = Bundle(url: u), let id = b.bundleIdentifier, sePuede(id), vistas[id] == nil,
                  b.object(forInfoDictionaryKey: "LSBackgroundOnly").map({ "\($0)" == "1" || "\($0)" == "true" }) != true else { return }
            var nombre = fm.displayName(atPath: u.path)
            if nombre.hasSuffix(".app") { nombre.removeLast(4) }
            vistas[id] = AppInstalada(id: id, nombre: nombre, ruta: u.path)
        }
        for c in carpetas {
            for u in contenido(c) {
                if u.pathExtension == "app" { mirar(u) }
                else if u.hasDirectoryPath { contenido(u).filter { $0.pathExtension == "app" }.forEach(mirar) }
            }
        }
        return vistas.values.sorted { $0.nombre.localizedStandardCompare($1.nombre) == .orderedAscending }
    }

    public static var carpetas: [URL] {
        ["/Applications", "/System/Applications", "/System/Cryptexes/App/System/Applications"].map { URL(fileURLWithPath: $0) }
            + [FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
    }
}
