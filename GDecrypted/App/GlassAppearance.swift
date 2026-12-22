import SwiftUI
import UIKit

enum AppPalette {
    static let accent = Color(uiColor: .label)
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let sheet = surface(0x1C1C1E, light: .systemGroupedBackground)
    static let selection = surface(0x2B2B2D, light: .tertiarySystemFill)
    static let panel = Color(uiColor: .secondarySystemGroupedBackground)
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

private nonisolated enum SheetContext: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var inAppSheet: Bool {
        get { self[SheetContext.self] }
        set { self[SheetContext.self] = newValue }
    }
}

private struct CanvasBackground: ViewModifier {
    @Environment(\.inAppSheet) private var presented
    func body(content: Content) -> some View {
        content.background((presented ? AppPalette.sheet : AppPalette.canvas).ignoresSafeArea())
    }
}

extension View {
    private func sheetSurface() -> some View {
        self.environment(\.inAppSheet, true)
            .presentationBackground(AppPalette.sheet)
            .tint(AppPalette.accent)
    }

    func appSheet<Panel: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil,
                               @ViewBuilder content: @escaping () -> Panel) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) {
            content().sheetSurface()
        }
    }

    func appSheet<Item: Identifiable, Panel: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil,
                                                   @ViewBuilder content: @escaping (Item) -> Panel) -> some View {
        sheet(item: item, onDismiss: onDismiss) { value in
            content(value).sheetSurface()
        }
    }

    func glassCanvas() -> some View {
        self.listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .modifier(CanvasBackground())
            .scrollDismissesKeyboard(.interactively)
            .pageSpacing()
    }

    @ViewBuilder private func pageSpacing() -> some View {
        if #available(iOS 17.0, *) {
            self.listSectionSpacing(20).contentMargins(.bottom, 20, for: .scrollContent)
        } else {
            self
        }
    }

    func searchSurface() -> some View {
        self.background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    func glassControl(prominent: Bool = false) -> some View {
        self.buttonStyle(IPAActionStyle(primary: prominent))
    }
}

struct IPAActionStyle: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(.callout.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .frame(minHeight: 34)
            .foregroundStyle(primary ? Color(uiColor: .systemBackground) : Color.primary)
            .background(primary ? AppPalette.accent : AppPalette.selection, in: Capsule())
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
    var body: some View {
        Image(systemName: name)
            .font(.system(size: 19, weight: .regular))
            .foregroundStyle(.primary)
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
                .foregroundStyle(.primary)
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

struct ScreenHeading: View {
    let title: LocalizedStringKey
    @Binding var collapsed: Bool
    var accountAction: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let accountAction {
                Button(action: accountAction) {
                    Image(systemName: "person.fill").font(.system(size: 16))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32).background(AppPalette.panel, in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Account")
            }
        }
        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: accountAction == nil ? 0 : 2,
                                 trailing: accountAction == nil ? 16 : 12))
        .listRowSeparator(.hidden).listRowBackground(Color.clear)
        .onAppear { collapsed = false }
        .onDisappear { collapsed = true }
    }
}
