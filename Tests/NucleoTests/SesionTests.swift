import Foundation
import Testing
@testable import Nucleo

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private func min(_ m: Double) -> Date { t0 + m * 60 }
private let siempre = DateInterval(start: t0 - 1e6, end: t0 + 1e6)
private func temporizador(_ m: Double, seguir: Bool = false) -> Sesion {
    Sesion(etiqueta: UUID(), modo: .temporizador, duracionPrevista: m * 60, bloqueo: true, silencio: true,
           seguir: seguir, inicio: t0)
}
private func cronometro() -> Sesion {
    Sesion(etiqueta: UUID(), modo: .cronometro, duracionPrevista: nil, bloqueo: false, silencio: false, inicio: t0)
}

@Suite struct TiempoYPausas {
    @Test func elTemporizadorAcabaSoloASuHora() {
        var s = temporizador(25)
        s.avanzar(hasta: min(24)); #expect(s.enCurso)
        s.avanzar(hasta: min(32))
        #expect(s.resultado == .completada); #expect(s.fin == min(25)); #expect(s.sumado(en: siempre) == 25 * 60)
    }
    @Test func acabaSoloDespuesDeUnaPausaQueSeAgota() {
        var s = temporizador(25)
        s.pausar(min(10)); s.avanzar(hasta: min(60)) // pausa hasta el 15, final en el 30
        #expect(s.resultado == .completada); #expect(s.fin == min(30)); #expect(s.sumado(en: siempre) == 25 * 60)
    }
    @Test func unCronometroOlvidadoSeParaALasTresHoras() {
        var s = cronometro(); s.pausar(min(30)); s.reanudar(min(34))
        s.avanzar(hasta: min(183)); #expect(s.enCurso)
        s.avanzar(hasta: min(600))
        #expect(s.resultado == .completada); #expect(s.fin == min(184)); #expect(s.sumado(en: siempre) == 180 * 60)
        var t = temporizador(25, seguir: true); t.avanzar(hasta: min(600)); #expect(t.fin == min(205))
    }
    @Test func noAcabaEnPausaNiConLaTapaCerrada() {
        var s = temporizador(25)
        s.pausar(min(24)); s.avanzar(hasta: min(28)); #expect(s.enPausa)
        s.suspender(min(28)); s.avanzar(hasta: min(500)); #expect(s.suspendida)
    }
    @Test func siLoEligesElTemporizadorSigueYCuentaTiempoExtra() {
        var s = temporizador(25, seguir: true)
        s.avanzar(hasta: min(24)); #expect(s.extra(min(24)) == nil)
        s.avanzar(hasta: min(32))
        #expect(s.enCurso); #expect(s.extra(min(32)) == TimeInterval(420)); #expect(s.tiempoVisible(min(32)) == 0)
        s.finalizar(min(32))
        #expect(s.resultado == .completada)
        #expect(s.sumado(en: siempre) == 32 * 60)
    }
    @Test func cuentaAtrasYHaciaArriba() {
        #expect(temporizador(25).tiempoVisible(min(5)) == 20 * 60)
        #expect(cronometro().tiempoVisible(min(5)) == 5 * 60)
    }
    @Test func laPausaNoSumaYRetrasaElFinal() {
        var s = temporizador(30)
        s.pausar(min(10)); #expect(s.enPausa)
        #expect(s.tiempoVisible(min(12)) == 20 * 60)
        #expect(s.pausaRestante(min(12)) == TimeInterval(180))
        s.reanudar(min(13)); #expect(!s.enPausa)
        #expect(s.extra(min(32.9)) == nil); #expect(s.extra(min(33)) == TimeInterval(0))
        s.finalizar(min(33)); #expect(s.resultado == .completada)
        #expect(s.sumado(en: siempre) == 30 * 60)
    }
    @Test func laPausaAcabaSolaALosCincoMinutos() {
        var s = cronometro()
        s.pausar(min(10)); s.avanzar(hasta: min(14.9)); #expect(s.enPausa)
        s.avanzar(hasta: min(20)); #expect(!s.enPausa)
        #expect(s.concentrado(hasta: min(20)) == 15 * 60)
    }
    @Test func cerrarLaTapaPausaYSigueAlVolver() {
        var s = temporizador(60)
        s.suspender(min(20)); #expect(s.suspendida)
        s.avanzar(hasta: min(500)); #expect(s.suspendida) // sin límite de 5 minutos
        s.pausar(min(500)); #expect(s.suspendida)
        s.reanudar(min(500))
        #expect(!s.suspendida); #expect(s.tiempoVisible(min(510)) == 30 * 60)
    }
    @Test func cerrarLaTapaEnPausaNoDejaQueSigaSola() {
        var s = cronometro()
        s.pausar(min(12)); s.suspender(min(14)); s.avanzar(hasta: min(300))
        #expect(s.concentrado(hasta: min(300)) == 12 * 60)
        s.reanudar(min(300)); #expect(s.concentrado(hasta: min(301)) == 13 * 60)
    }
    @Test func pausasIlimitadas() {
        var s = cronometro()
        for i in 0..<20 { s.pausar(min(Double(i) * 10 + 5)); s.reanudar(min(Double(i) * 10 + 8)) }
        #expect(s.concentrado(hasta: min(200)) == 140 * 60)
    }
    @Test func pausarDosVecesOReanudarSinPausaNoHaceNada() {
        var s = cronometro()
        s.reanudar(min(1)); #expect(s.tramos.count == 1)
        s.pausar(min(2)); s.pausar(min(3)); #expect(s.tramos.count == 2)
    }
    @Test func relojHaciaAtrasNoDaTiempoNegativo() {
        var s = cronometro()
        s.finalizar(min(-30))
        #expect(s.concentrado(hasta: min(0)) == 0)
        #expect(s.fin == t0)
    }
    @Test func medianocheSeReparteEntreLosDosDias() {
        var s = cronometro()
        s.finalizar(min(40))
        let corte = min(15)
        #expect(s.sumado(en: DateInterval(start: min(-600), end: corte)) == 15 * 60)
        #expect(s.sumado(en: DateInterval(start: corte, end: min(600))) == 25 * 60)
    }
}

@Suite struct ReglaDeLosDiezMinutos {
    @Test func antesDeDiezPenalizaPeroSuma() {
        for var s in [temporizador(60), cronometro()] {
            s.finalizar(min(9.5))
            #expect(s.resultado == .cancelada); #expect(s.resultado?.penaliza == true)
            #expect(s.sumado(en: siempre) == 9.5 * 60)
        }
    }
    @Test func cronometroDesdeDiezEstaCompletado() {
        var s = cronometro(); s.finalizar(min(10)); #expect(s.resultado == .completada)
    }
    @Test func temporizadorDe60ParadoEnEl30Suma30SinCompletar() {
        var s = temporizador(60); s.finalizar(min(30))
        #expect(s.resultado == .paradaAntes)
        #expect(s.sumado(en: DateInterval(start: min(-60), end: min(600))) == 30 * 60)
    }
    @Test func elTiempoEnPausaNoAyudaALlegarADiez() {
        var s = cronometro(); s.pausar(min(8)); s.finalizar(min(12))
        #expect(s.resultado == .cancelada)
    }
    @Test func temporizadorNuncaDuraMenosDeDiez() {
        #expect(temporizador(3).duracionPrevista == 600)
    }
    @Test func finalizarDosVecesNoCambiaNada() {
        var s = temporizador(25); s.finalizar(min(12)); s.finalizar(min(40))
        #expect(s.resultado == .paradaAntes); #expect(s.fin == min(12))
    }
    @Test func unaSesionEnCursoTodaviaNoSuma() { #expect(cronometro().sumado(en: siempre) == 0) }
}

@Suite struct Recuperacion {
    @Test func cierreCortoSiguePeroEseRatoNoSuma() {
        var s = temporizador(60); s.recuperar(ultimaSenal: min(20), ahora: min(23))
        #expect(s.suspendida); s.reanudar(min(23))
        #expect(s.concentrado(hasta: min(25)) == 22 * 60)
    }
    @Test func cierreLargoSeGuardaHastaDondeLlego() {
        var s = cronometro(); s.recuperar(ultimaSenal: min(20), ahora: min(600))
        #expect(s.resultado == .completada); #expect(s.fin == min(20))
        var t = temporizador(60); t.recuperar(ultimaSenal: min(20), ahora: min(600))
        #expect(t.resultado == .paradaAntes)
        var x = temporizador(15); x.recuperar(ultimaSenal: min(20), ahora: min(600))
        #expect(x.resultado == .completada)
    }
    @Test func cierreLargoAntesDeDiezPenalizaYSuma() {
        var s = temporizador(60); s.recuperar(ultimaSenal: min(4), ahora: min(600))
        #expect(s.resultado == .cancelada); #expect(s.sumado(en: siempre) == 4 * 60)
    }
    @Test func tapaCerradaYBateriaAgotada() {
        var s = cronometro(); s.suspender(min(20)); s.recuperar(ultimaSenal: min(20), ahora: min(900))
        #expect(s.resultado == .completada); #expect(s.sumado(en: siempre) == 20 * 60)
    }
}

@Suite struct Guardado {
    func almacen() throws -> Almacen {
        try Almacen(carpeta: FileManager.default.temporaryDirectory.appendingPathComponent("sf-\(UUID())"))
    }
    @Test func guardaYLeeTodo() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        var d = Datos(); let e = Etiqueta(nombre: "Biosensores", color: "azul")
        var s = Sesion(etiqueta: e.id, modo: .cronometro, duracionPrevista: nil, bloqueo: true, silencio: true, inicio: t0)
        s.pausar(min(11)); s.reanudar(min(12)); s.suspender(min(20)); s.reanudar(min(22)); s.finalizar(min(30)); s.valoracion = 4
        s.intentos = [IntentoApertura(app: "com.ejemplo", hora: min(5))]
        d.etiquetas = [e]; d.sesiones = [s]
        try a.guardar(d)
        let leido = try a.cargar()
        #expect(leido.datos == d); #expect(leido.apartado == nil)
    }
    @Test func borrarTodoDejaLoQueSeSalva() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        try a.guardar(Datos()); try Data("x".utf8).write(to: a.carpeta.appendingPathComponent("silencio-puesto"))
        try a.borrarTodo(salvo: ["silencio-puesto"], quitar: { try FileManager.default.removeItem(at: $0) })
        let quedan = try FileManager.default.contentsOfDirectory(atPath: a.carpeta.path)
        #expect(quedan == ["silencio-puesto"])
        #expect(try a.cargar().datos == Datos())
    }
    @Test func renombrarConservaElHistorial() throws {
        var e = Etiqueta(nombre: "Bio", color: "azul")
        let s = Sesion(etiqueta: e.id, modo: .cronometro, duracionPrevista: nil, bloqueo: false, silencio: false, inicio: t0)
        e.nombre = "Biosensores"; e.archivada = true
        #expect(s.etiqueta == e.id)
    }
    @Test func unArchivoDanadoSeApartaYNoSeBorra() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        try Data("{roto".utf8).write(to: a.archivoDatos)
        let r = try a.cargar()
        #expect(r.datos == Datos())
        #expect(try Data(contentsOf: #require(r.apartado)) == Data("{roto".utf8))
    }
    @Test func datosDeUnaVersionPosteriorNoSeTocan() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        let futuro = Data(#"{"version": 99}"#.utf8); try futuro.write(to: a.archivoDatos)
        #expect(throws: ErrorAlmacen.versionPosterior(99)) { try a.cargar() }
        #expect(try Data(contentsOf: a.archivoDatos) == futuro)
    }
    @Test func leeLosDatosDeLaPrimeraVersion() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        let id = UUID()
        try Data("""
        {"version":1,"etiquetas":[{"id":"\(id)","nombre":"Bio","color":"azul","archivada":false}],
         "configuracion":{"etiqueta":"\(id)","modo":"cronometro","minutos":45,"bloqueo":false,"silencio":false},
         "sesiones":[{"id":"\(id)","origen":"mac","etiqueta":"\(id)","modo":"cronometro","bloqueo":false,"silencio":false,
           "resultado":"cancelada","intentos":[],"tramos":[{"tipo":"concentracion","inicio":100,"fin":160,"zona":"Europe/Madrid"}]}]}
        """.utf8).write(to: a.archivoDatos)
        let r = try a.cargar()
        #expect(r.apartado == nil); #expect(r.datos.sesiones.first?.valoracion == nil)
        #expect(r.datos.configuracion.modo == .cronometro); #expect(r.datos.grupos.isEmpty)
        // Al guardar, la configuración pasa a su archivo sin perderse.
        try a.guardar(r.datos); #expect(try a.cargar().datos == r.datos)
    }
    @Test func cambiarLaConfiguracionNoTocaElHistorial() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        try a.guardar(Datos()); let antes = try Data(contentsOf: a.archivoDatos)
        try a.guardarConfiguracion(Configuracion(minutos: 90))
        #expect(try Data(contentsOf: a.archivoDatos) == antes); #expect(try a.cargar().datos.configuracion.minutos == 90)
    }
    @Test func unHistorialDanadoVuelveDeLaCopiaDiaria() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        var d = Datos(); d.etiquetas = [Etiqueta(nombre: "Bio", color: "azul")]; d.grupos = [Grupo(nombre: "4º")]
        try a.guardar(d, hoy: min(0)); try a.guardar(d, hoy: min(0)) // la segunda vez ya hay algo que copiar
        try Data("{roto".utf8).write(to: a.archivoDatos)
        let r = try a.cargar()
        #expect(r.datos == d); #expect(r.copia != nil); #expect(r.apartado != nil)
        #expect(try a.cargar().datos == d) // y queda puesta para la próxima vez
    }
    @Test func soloSeGuardanLasUltimasCopias() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        for dia in 0..<20 { try a.guardar(Datos(), hoy: min(Double(dia) * 1440)); try a.guardar(Datos(), hoy: min(Double(dia) * 1440)) }
        #expect(a.copias().count == Almacen.copiasMaximas)
    }
    @Test func sesionActivaSeGuardaYSeQuita() throws {
        let a = try almacen(); defer { try? FileManager.default.removeItem(at: a.carpeta) }
        let x = SesionActiva(sesion: cronometro(), ultimaSenal: min(3))
        try a.guardarActiva(x); #expect(a.cargarActiva() == x)
        try a.guardarActiva(nil); #expect(a.cargarActiva() == nil)
    }
    @Test func formato() {
        #expect(Formato.reloj(65) == "1:05"); #expect(Formato.reloj(3725) == "1:02:05")
        #expect(Formato.duracion(4800) == "1 h 20 min"); #expect(Formato.duracion(7200) == "2 h")
    }
}
