import SwiftUI
import UIKit

enum ZigmaPalette {
    static let canvas = adaptive(light: UIColor(red: 0.955, green: 0.963, blue: 0.944, alpha: 1), dark: UIColor(red: 0.075, green: 0.095, blue: 0.087, alpha: 1))
    static let surface = adaptive(light: .white, dark: UIColor(red: 0.12, green: 0.15, blue: 0.135, alpha: 1))
    static let elevated = adaptive(light: UIColor(red: 0.925, green: 0.941, blue: 0.916, alpha: 1), dark: UIColor(red: 0.16, green: 0.195, blue: 0.174, alpha: 1))
    static let ink = adaptive(light: UIColor(red: 0.105, green: 0.157, blue: 0.131, alpha: 1), dark: UIColor(red: 0.92, green: 0.95, blue: 0.92, alpha: 1))
    static let secondaryInk = adaptive(light: UIColor(red: 0.34, green: 0.39, blue: 0.35, alpha: 1), dark: UIColor(red: 0.69, green: 0.74, blue: 0.69, alpha: 1))
    static let accent = adaptive(light: UIColor(red: 0.16, green: 0.35, blue: 0.27, alpha: 1), dark: UIColor(red: 0.43, green: 0.72, blue: 0.56, alpha: 1))
    static let accentContrast = adaptive(light: .white, dark: UIColor(red: 0.055, green: 0.12, blue: 0.086, alpha: 1))
    static let line = adaptive(light: UIColor(red: 0.84, green: 0.87, blue: 0.82, alpha: 1), dark: UIColor(red: 0.25, green: 0.30, blue: 0.26, alpha: 1))
    static let mapFloor = adaptive(light: UIColor(red: 0.968, green: 0.971, blue: 0.949, alpha: 1), dark: UIColor(red: 0.17, green: 0.20, blue: 0.17, alpha: 1))
    static let mapWall = adaptive(light: UIColor(red: 0.48, green: 0.58, blue: 0.47, alpha: 1), dark: UIColor(red: 0.59, green: 0.72, blue: 0.56, alpha: 1))
    static let mapDetail = adaptive(light: UIColor(red: 0.77, green: 0.66, blue: 0.46, alpha: 1), dark: UIColor(red: 0.83, green: 0.72, blue: 0.51, alpha: 1))
    static let success = Color(uiColor: UIColor.systemGreen)
    static let warning = Color(uiColor: UIColor.systemOrange)
    static let danger = Color(uiColor: UIColor.systemRed)
    static let info = Color(uiColor: UIColor.systemBlue)

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

enum ZigmaSpacing {
    static let compact: CGFloat = 8
    static let regular: CGFloat = 14
    static let roomy: CGFloat = 20
    static let large: CGFloat = 28
    static let radius: CGFloat = 22
}

struct ZigmaCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: ZigmaSpacing.regular) {
            content
        }
        .padding(ZigmaSpacing.roomy)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZigmaPalette.surface, in: RoundedRectangle(cornerRadius: ZigmaSpacing.radius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: ZigmaSpacing.radius, style: .continuous)
                .strokeBorder(ZigmaPalette.line.opacity(0.7), lineWidth: 0.7)
        }
    }
}

struct SectionLabel: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(ZigmaPalette.ink)
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(ZigmaPalette.secondaryInk)
            }
        }
    }
}

struct StatusPill: View {
    let title: String
    let symbol: String
    let color: Color

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(color.opacity(0.12), in: Capsule())
            .accessibilityElement(children: .combine)
    }
}
