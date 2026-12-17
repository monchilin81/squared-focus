import Nucleo
import SwiftUI

/// Abrir al iniciar sesión, los intentos, el atajo del silencio y tus datos: dónde están, exportarlos y borrarlos.
struct AjustesView: View {
    let estado: Estado
    let volver: () -> Void
    @State private var abrirAlIniciar = Inicio.activo
    @State private var borrando = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button("Volver", systemImage: "chevron.left", action: volver).labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 28))
                Text("Ajustes").font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            VStack(spacing: 10) {
                Toggle(isOn: Binding(get: { abrirAlIniciar }, set: { Inicio.activo = $0; abrirAlIniciar = Inicio.activo })) {
                    Text("Abrir al iniciar sesión")
                }
                Divider()
                Toggle(isOn: Binding(get: { estado.configuracion.registrarIntentos != false },
                                     set: { estado.configuracion.registrarIntentos = $0 ? nil : false })) {
                    Text("Guardar los intentos de abrir apps bloqueadas")
                }
            }
            .toggleStyle(Interruptor()).font(.callout).tarjeta()

            HStack {
                Label(estado.atajoListo == false ? String(localized: "Falta añadir el atajo del silencio") : String(localized: "Atajo del silencio listo"),
                      systemImage: estado.atajoListo == false ? "moon" : "moon.fill")
                Spacer()
                if estado.atajoListo == false {
                    Button("Añadir") { estado.instalarAtajo() }.buttonStyle(BotonCapsula())
                }
            }
            .font(.callout).tarjeta()

            VStack(alignment: .leading, spacing: 10) {
                Text("Tus datos").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Text("Todo se guarda solo en este Mac. No sale nada de aquí salvo lo que exportes tú.")
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                fila("Mostrar en el Finder", "folder") { estado.mostrarDatos() }
                fila("Exportar historial…", "square.and.arrow.up") { estado.exportar() }
                if borrando {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Se borran tus sesiones, asignaturas y ajustes. Van a la Papelera, por si fue sin querer.")
                            .font(.callout).fixedSize(horizontal: false, vertical: true)
                        HStack {
                            Button("Borrar todo") { cambiar { estado.borrarTodo(); borrando = false } }
                                .buttonStyle(BotonCapsula()).foregroundStyle(.red)
                            Button("Cancelar") { cambiar { borrando = false } }.buttonStyle(BotonCapsula())
                        }
                    }
                    .transition(Estilo.relevo)
                } else {
                    fila("Borrar todos los datos…", "trash") { cambiar { borrando = true } }.foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .tarjeta()

            Text("Squared Focus \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onAppear { abrirAlIniciar = Inicio.activo; estado.comprobarAtajo() }
    }

    private func fila(_ texto: LocalizedStringKey, _ icono: String, accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            HStack(spacing: 8) {
                Image(systemName: icono).frame(width: 16)
                Text(texto)
                Spacer()
            }
            .font(.callout).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func cambiar(_ accion: () -> Void) { withAnimation(sinMovimiento ? nil : Estilo.cambio, accion) }
}
