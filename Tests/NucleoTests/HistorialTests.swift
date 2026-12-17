import Foundation
import Testing
@testable import Nucleo

/// 2026-12-17 a las 10:00 en Madrid (jueves).
private let t0 = Date(timeIntervalSince1970: 1_797_498_000)
private func min(_ m: Double) -> Date { t0 + m * 60 }
private let madrid = TimeZone(identifier: "Europe/Madrid")!
private var cal: Calendar { var c = Historial.calendario; c.timeZone = madrid; return c }

private func sesion(_ etiqueta: UUID, desde: Double, pausaEn: Double? = nil, hasta: Double) -> Sesion {
    var s = Sesion(etiqueta: etiqueta, modo: .cronometro, duracionPrevista: nil, bloqueo: false, silencio: true,
                   inicio: min(desde), zona: madrid)
    if let p = pausaEn { s.pausar(min(p), zona: madrid); s.reanudar(min(p + 3), zona: madrid) }
    s.finalizar(min(hasta), zona: madrid)
    return s
}

@Suite struct HistorialTests {
    let bio = UUID(), mates = UUID()

    @Test func sumaHoySemanaYPorAsignatura() {
        let s = [sesion(bio, desde: 0, pausaEn: 20, hasta: 53),        // 50 min
                 sesion(mates, desde: 60, hasta: 65),                  // 5 min, cancelada
                 sesion(bio, desde: -2 * 1440, hasta: -2 * 1440 + 30), // martes, 30 min
                 sesion(mates, desde: -8 * 1440, hasta: -8 * 1440 + 40)] // semana pasada
        #expect(Historial.sumado(s, en: Historial.dia(t0, cal)) == 55 * 60)
        #expect(Historial.sumado(s, en: Historial.semana(t0, cal)) == 85 * 60)
        #expect(Historial.total(s) == 125 * 60)
        let p = Historial.porEtiqueta(s)
        #expect(p.map(\.etiqueta) == [bio, mates]); #expect(p.map(\.tiempo) == [80 * 60, 45 * 60])
    }

    @Test func laSemanaEmpiezaEnLunes() {
        let w = Historial.semana(t0, cal)
        #expect(cal.component(.weekday, from: w.start) == 2)
        #expect(w.contains(min(-3 * 1440)) && !w.contains(min(-4 * 1440)))
    }

    @Test func agrupaPorDiaDeMasRecienteAMasAntiguo() {
        let s = [sesion(bio, desde: -1440, hasta: -1400), sesion(bio, desde: 0, hasta: 20), sesion(mates, desde: 30, hasta: 50)]
        let d = Historial.porDia(s, cal)
        #expect(d.count == 2)
        #expect(d[0].sesiones.map(\.inicio) == [min(30), min(0)])
    }

    @Test func elCSVSeparaLasPausasYLeeComoForest() {
        let s = [sesion(bio, desde: 0, pausaEn: 20, hasta: 53), sesion(mates, desde: 60, hasta: 65)]
        let csv = Historial.csv(s) { $0 == bio ? "Biosensores, teoría" : "Mates \"II\"" }
        let lineas = csv.split(separator: "\n").map(String.init)
        #expect(lineas == [
            "Start Time,End Time,Tag,Note,Tree Type,Is Success",
            "2026-12-17T10:00:00+01:00,2026-12-17T10:20:00+01:00,\"Biosensores, teoría\",parte 1 de 2,Squared Focus,True",
            "2026-12-17T10:23:00+01:00,2026-12-17T10:53:00+01:00,\"Biosensores, teoría\",parte 2 de 2,Squared Focus,True",
            "2026-12-17T11:00:00+01:00,2026-12-17T11:05:00+01:00,\"Mates \"\"II\"\"\",,Squared Focus,False",
        ])
    }

    @Test func enUTCNoEscribeZ() {
        #expect(Historial.fecha(t0, "UTC") == "2026-12-17T09:00:00+00:00")
    }
}
