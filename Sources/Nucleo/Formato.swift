import Foundation

public enum Formato {
    /// 24:05, o 1:24:05 a partir de una hora.
    public static func reloj(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
                         : String(format: "%d:%02d", s / 60, s % 60)
    }
    /// El tiempo de una sesión como se enseña en la barra y en el panel: «+3:12» si es extra.
    public static func relojSesion(_ s: Sesion, _ ahora: Date) -> String {
        if let p = s.pausaRestante(ahora) { return reloj(p.rounded(.up)) }
        if let extra = s.extra(ahora) { return "+" + reloj(extra) }
        let t = s.tiempoVisible(ahora)
        return reloj(s.modo == .temporizador ? t.rounded(.up) : t)
    }
    /// 45 min, 1 h, 1 h 20 min.
    public static func duracion(_ t: TimeInterval) -> String {
        let m = max(0, Int(t / 60))
        if m < 60 { return "\(m) min" }
        return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
    }
}
