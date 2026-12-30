import SwiftUI

/// Liquid Glass on macOS 26 and later, and the flat translucent look before that.
enum GlassSwitch {
    /// Off while drawing screenshots: Liquid Glass is drawn by the window server, so offscreen
    /// renders show nothing where it is. Screenshots show the macOS 15 look instead.
    static var on = true
}

extension View {
    @ViewBuilder
    func surface<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false, fallback: Color) -> some View {
        if #available(macOS 26, *), GlassSwitch.on {
            self.glassEffect(Glass.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            self.background(shape.fill(fallback))
        }
    }

    /// Groups the glass surfaces inside, so they render together and blend when they come close.
    @ViewBuilder
    func glassGroup(spacing: CGFloat = 8) -> some View {
        if #available(macOS 26, *), GlassSwitch.on {
            GlassEffectContainer(spacing: spacing) { self }
        } else {
            self
        }
    }
}

/// The main button: tinted glass on macOS 26, a crimson fill before that.
struct PrimaryButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        if #available(macOS 26, *), GlassSwitch.on {
            Button(action: action) {
                Text(title).font(.system(size: 13, weight: .semibold)).frame(minWidth: 108).padding(.vertical, 3)
            }
            .buttonStyle(.glassProminent).tint(Look.accent).controlSize(.large)
        } else {
            Button(title, action: action).buttonStyle(Primary())
        }
    }
}
