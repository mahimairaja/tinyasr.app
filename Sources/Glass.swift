import SwiftUI

/// Liquid Glass on macOS 26 and later, and the flat translucent look before that.
enum GlassSwitch {
    /// Off while drawing screenshots: Liquid Glass is drawn by the window server, so offscreen
    /// renders show nothing where it is. Screenshots show the macOS 15 look instead.
    static var on = true
}

extension View {
    @ViewBuilder
    func surface<S: Shape>(_ shape: S, tint: Color? = nil, fallback: Color) -> some View {
        if #available(macOS 26, *), GlassSwitch.on {
            self.glassEffect(Glass.regular.tint(tint), in: shape)
        } else {
            self.background(shape.fill(fallback))
        }
    }
}
