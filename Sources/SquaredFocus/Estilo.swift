import SwiftUI

enum Estilo {
    static let cambio = Animation.smooth(duration: 0.28 * lento)
    static let toque = Animation.smooth(duration: 0.2 * lento)
    /// Lo que se va desaparece enseguida y lo que llega espera un instante: los textos no se pisan.
    static var relevo: AnyTransition { .asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.18 * lento).delay(0.08 * lento)),
        removal: .opacity.animation(.easeOut(duration: 0.1 * lento))) }
    #if DEBUG
    /// Solo para pruebas: alarga las animaciones para poder mirarlas fotograma a fotograma.
    static let lento = ProcessInfo.processInfo.environment["SF_LENTO"].flatMap(Double.init) ?? 1
    #else
    static let lento = 1.0
    #endif
}

/// Mide lo que su contenido, hasta un máximo. Con un ScrollView dentro, solo se desplaza si no cabe.
struct AltoMaximo: Layout {
    let maximo: CGFloat
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let s = subviews.first?.sizeThatFits(ProposedViewSize(width: p.width, height: nil)) ?? .zero
        return CGSize(width: p.width ?? s.width, height: min(s.height, maximo))
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: b.origin, proposal: ProposedViewSize(b.size))
    }
}

/// Interruptor dibujado aquí: el del sistema no se funde bien con el resto al cambiar de pantalla.
struct Interruptor: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    func makeBody(configuration c: Configuration) -> some View {
        Button { withAnimation(sinMovimiento ? nil : Estilo.toque) { c.isOn.toggle() } } label: {
            HStack {
                c.label
                Spacer()
                Capsule().fill(c.isOn ? Color.accentColor : Color.primary.opacity(0.16)).frame(width: 30, height: 18)
                    .overlay(alignment: c.isOn ? .trailing : .leading) {
                        Circle().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 0.5).padding(2)
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

extension View {
    /// Tarjeta suave con esquinas redondeadas.
    func tarjeta(_ relleno: CGFloat = 12) -> some View {
        let forma = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return padding(relleno).frame(maxWidth: .infinity)
            .background(.primary.opacity(0.05), in: forma)
            .clipShape(forma) // al crecer o encoger, lo de dentro no se sale
            .overlay { forma.strokeBorder(.primary.opacity(0.06)) }
            .geometryGroup() // se mueve entera, sin que sus textos se adelanten
    }
}

/// Botón en cápsula: el principal va relleno y el resto, en tono suave.
struct BotonCapsula: ButtonStyle {
    var principal = false
    @Environment(\.isEnabled) private var activo
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var encima = false

    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 14, weight: .semibold)).lineLimit(1)
            .frame(maxWidth: .infinity).frame(height: 38)
            .contentTransition(.opacity)
            .foregroundStyle(principal ? Color.white : Color.primary)
            .background {
                // Dos capas que se funden, para que el cambio de color se pueda animar.
                Capsule().fill(.primary.opacity(encima ? 0.12 : 0.08)).opacity(principal ? 0 : 1)
                Capsule().fill(Color.accentColor.gradient).opacity(principal ? 1 : 0)
            }
            .brightness(principal && encima ? 0.04 : 0)
            .contentShape(Capsule())
            .scaleEffect(c.isPressed && !sinMovimiento ? 0.97 : 1)
            .opacity(activo ? 1 : 0.4)
            .onHover { encima = $0 }
            .animation(Estilo.toque, value: c.isPressed).animation(Estilo.toque, value: encima)
    }
}

/// Botón redondo para un icono o un número.
struct BotonRedondo: ButtonStyle {
    var lado: CGFloat = 32
    var marcado = false
    @Environment(\.isEnabled) private var activo
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var encima = false

    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 13, weight: .semibold)).monospacedDigit()
            .frame(width: lado, height: lado)
            .foregroundStyle(marcado ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(marcado ? AnyShapeStyle(Color.accentColor)
                                : AnyShapeStyle(.primary.opacity(encima ? 0.13 : 0.07)), in: Circle())
            .contentShape(Circle())
            .scaleEffect(c.isPressed && !sinMovimiento ? 0.92 : 1)
            .opacity(activo ? 1 : 0.35)
            .onHover { encima = $0 }
            .animation(Estilo.toque, value: c.isPressed).animation(Estilo.toque, value: encima)
    }
}

/// Selector en cápsula con una pastilla que se desliza.
struct SelectorCapsula<V: Hashable>: View {
    @Binding var valor: V
    let opciones: [(V, String)]
    @Namespace private var espacio
    @Environment(\.colorScheme) private var oscuro
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        HStack(spacing: 2) {
            ForEach(opciones, id: \.0) { v, texto in
                Button { withAnimation(sinMovimiento ? nil : Estilo.cambio) { valor = v } } label: {
                    Text(texto).font(.system(size: 13, weight: .medium))
                        .foregroundStyle(valor == v ? .primary : .secondary)
                        .frame(maxWidth: .infinity).frame(height: 28)
                        .background {
                            if valor == v {
                                Capsule().fill(oscuro == .dark ? AnyShapeStyle(.white.opacity(0.18)) : AnyShapeStyle(.white)).shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                                    .matchedGeometryEffect(id: "pastilla", in: espacio)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(valor == v ? .isSelected : [])
            }
        }
        .padding(3).background(.primary.opacity(0.07), in: Capsule()).geometryGroup()
    }
}

/// Anillo de progreso con el tiempo dentro.
struct Anillo<Contenido: View>: View {
    let progreso: Double
    let color: Color
    @ViewBuilder let contenido: Contenido

    var body: some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.08), lineWidth: 9)
            Circle().trim(from: 0, to: min(1, max(0.001, progreso)))
                .stroke(color.gradient, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progreso)
            contenido
        }
        .frame(width: 176, height: 176).padding(5)
    }
}
