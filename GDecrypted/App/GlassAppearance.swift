import SwiftUI
import UIKit

enum AppPalette {
    static let accent = Color(.sRGB, red: 83.0 / 255, green: 148.0 / 255, blue: 247.0 / 255)
    static let canvas = surface(0x000000, light: .systemGroupedBackground)
    static let sidebar = surface(0x101011, light: .secondarySystemBackground)
    static let selection = surface(0x2B2B2D, light: .tertiarySystemFill)
    static let panel = surface(0x1C1C1E, light: .secondarySystemGroupedBackground)
    static let field = surface(0x1C1C1E, light: .secondarySystemGroupedBackground)
    static let counter = surface(0x252527, light: .quaternarySystemFill)
    static let muted = surface(0x98989F, light: .secondaryLabel)

    private static func surface(_ rgb: Int, light: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            guard traits.userInterfaceStyle == .dark else { return light.resolvedColor(with: traits) }
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}


extension View {
    func glassCanvas() -> some View {
        self.scrollContentBackground(.hidden)
            .background(AppPalette.canvas.ignoresSafeArea())
            .environment(\.defaultMinListRowHeight, 48)
    }

    func searchSurface() -> some View {
        self.background(AppPalette.field,
                        in: Capsule())
    }

    func glassControl(prominent: Bool = false) -> some View {
        self.buttonStyle(IPAActionStyle(primary: prominent))
    }
}

struct IPAActionStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        let blue = AppPalette.accent
        let pressed = configuration.isPressed
        return configuration.label
            .font(.callout.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .frame(minHeight: 34)
            .foregroundStyle(primary ? Color(red: 0.02, green: 0.10, blue: 0.22) : (contrast == .increased ? Color.primary : blue))
            .background(primary ? blue : blue.opacity(pressed ? 0.23 : 0.11), in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(enabled ? (pressed ? 0.78 : 1) : 0.45)
            .scaleEffect(pressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: pressed)
    }
}

struct GlassRowStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .background(AppPalette.selection.opacity(configuration.isPressed ? 1 : 0),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(enabled ? 1 : 0.5)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14),
                       value: configuration.isPressed)
    }
}

struct SymbolTile: View {
    let name: String
    var color: Color = .accentColor
    var body: some View {
        Image(name).resizable().scaledToFit().frame(width: 22, height: 22)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 24, height: 24)
            .accessibilityHidden(true)
    }
}

struct LibraryPlaceholder: View {
    let icon: String
    let title: String
    let detail: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.accentColor)
                .frame(width: 56, height: 56)
                .background(AppPalette.panel, in: Circle())
                .accessibilityHidden(true)
            Text(title).font(.title3.weight(.semibold))
            Text(detail).font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: 340)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .accessibilityElement(children: .combine)
    }
}
