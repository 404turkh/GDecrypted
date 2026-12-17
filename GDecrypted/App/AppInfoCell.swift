import SwiftUI

public struct AppInfoCell: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    public init() {}

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(spacing: 18))
        layout {
            Image("BrandMark")
                .resizable().scaledToFit()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                Text(verbatim: "GDecrypted")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .minimumScaleFactor(0.78)
                Text("Version \(version)")
                    .font(.subheadline.weight(.medium)).monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}
