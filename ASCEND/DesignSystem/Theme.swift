import SwiftUI
import Observation

public enum AscendTheme {
    // Primary Atmospheric Colors
    public static var backgroundDark: Color { Color(hex: ElementalAppearance.shared.selected.background) }
    public static var backgroundSurface: Color { backgroundDark.opacity(0.96) }
    public static var cardBackground: Color { Color(hex: ElementalAppearance.shared.selected.surface).opacity(0.94) }
    public static var cardBorder: Color { deepViolet.opacity(0.32) }
    
    // Core Accent Colors
    public static var electricBlue: Color { Color(hex: ElementalAppearance.shared.selected.accent) }
    public static var deepViolet: Color { Color(hex: ElementalAppearance.shared.selected.secondary) }
    public static var cyberCyan: Color { Color(hex: ElementalAppearance.shared.selected.light) }
    public static var metallicGold: Color { Color(hex: ElementalAppearance.shared.selected.light) }
    public static let imperialPurple = Color(hex: "#6D28D9")
    public static let energeticCoral = Color(hex: "#FF6584")
    public static let emeraldRecovery = Color(hex: "#10B981")
    
    // Text Hierarchy
    public static let textPrimary = Color(hex: "#FAF3F2")
    public static let textSecondary = Color(hex: "#BCB5CB")
    public static let textTertiary = Color(hex: "#A29AAE")
    
    // Gradients
    public static var primaryGradient: LinearGradient { LinearGradient(
        colors: [electricBlue, deepViolet],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    ) }
    
    public static let goldGradient = LinearGradient(
        colors: [Color(hex: "#FDE68A"), Color(hex: "#D97706")],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    
    public static var worldIslandGradient: LinearGradient { LinearGradient(
        colors: [Color(hex: ElementalAppearance.shared.selected.surface), backgroundDark],
        startPoint: .top,
        endPoint: .bottom
    ) }
    
    public static var celestialSkybox: LinearGradient { LinearGradient(
        colors: [
            backgroundDark,
            Color(hex: ElementalAppearance.shared.selected.surface),
            backgroundDark
        ],
        startPoint: .top,
        endPoint: .bottom
    ) }
}

public extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}


@Observable
public final class ElementalAppearance {
    public static let shared = ElementalAppearance()
    public private(set) var selected: ElementalPalette = .mosslight
    public func apply(_ palette: ElementalPalette) { selected = palette }
    private init() {}
}

/// A scale-independent emblem drawn from the geometry of the selected element.
public struct ElementalEmblem: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            let palette = ElementalAppearance.shared.selected
            let scale = min(size.width, size.height) / 120
            let accent = Color(hex: palette.accent)
            let highlight = Color(hex: palette.light)
            func point(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: size.width / 2 + x * scale, y: size.height / 2 + y * scale)
            }
            func stroke(_ nodes: [(Double, Double)], color: Color, width: Double = 1.5) {
                guard let first = nodes.first else { return }
                var path = Path()
                path.move(to: point(first.0, first.1))
                for (x, y) in nodes.dropFirst() { path.addLine(to: point(x, y)) }
                context.stroke(path, with: .color(color), style: StrokeStyle(
                    lineWidth: width * scale, lineCap: .round, lineJoin: .round
                ))
            }
            let frame = CGRect(origin: point(-52, -52), size: CGSize(width: 104 * scale, height: 104 * scale))
            context.fill(Path(ellipseIn: frame), with: .radialGradient(
                Gradient(colors: [accent.opacity(0.24), accent.opacity(0.02)]),
                center: point(0, 0), startRadius: 0, endRadius: 52 * scale
            ))
            context.stroke(Path(ellipseIn: frame), with: .color(accent.opacity(0.55)), lineWidth: scale)
            switch palette {
            case .mosslight:
                stroke([(0, 34), (0, -28)], color: highlight)
                for side in [-1.0, 1.0] {
                    stroke([(0, 19), (side * 18, 4), (side * 28, -16), (side * 10, -8), (0, 5)], color: accent)
                    stroke([(0, -5), (side * 8, -18), (0, -33)], color: highlight)
                }
            case .tideglass:
                for offset in [-17.0, 0, 17] {
                    stroke([(-34, offset + 3), (-20, offset - 5), (-7, offset - 5),
                            (7, offset + 4), (20, offset + 4), (34, offset - 4)], color: offset == 0 ? highlight : accent)
                }
            case .quartzline:
                stroke([(0, -35), (26, -12), (21, 21), (0, 35), (-21, 21), (-26, -12), (0, -35)], color: accent)
                stroke([(0, -35), (9, -10), (0, 35), (-9, -10), (0, -35)], color: highlight)
                stroke([(-26, -12), (-9, -10), (9, -10), (26, -12)], color: accent)
            case .windtrace:
                stroke([(-34, 6), (-5, 6), (9, -5), (28, -5), (34, -13), (30, -21), (21, -21)], color: highlight)
                stroke([(-24, 21), (5, 21), (16, 13), (27, 13)], color: accent)
                stroke([(-26, -9), (-10, -9), (2, -19), (12, -19)], color: accent)
            case .sunforge:
                stroke([(0, -21), (21, 0), (0, 21), (-21, 0), (0, -21)], color: highlight)
                for index in 0..<8 {
                    let angle = Double(index) * .pi / 4
                    stroke([(cos(angle) * 29, sin(angle) * 29),
                            (cos(angle) * 41, sin(angle) * 41)], color: accent)
                }
            case .emberwake:
                for side in [-1.0, 1.0] {
                    stroke([(side * 22, 27), (side * 22, 6), (side * 33, -6),
                            (side * 12, 0), (side * 7, 13)], color: accent)
                }
                stroke([(0, -37), (12, -15), (0, 0), (-12, -15), (0, -37)], color: highlight)
                stroke([(-9, 29), (0, 15), (9, 29)], color: highlight)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

public struct ElementalRealmBanner: View {
    public let name: String
    public init(name: String) { self.name = name }
    public var body: some View {
        let palette = ElementalAppearance.shared.selected
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                Label("\(palette.name.uppercased())", systemImage: palette.symbol)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.7)
                    .foregroundColor(AscendTheme.cyberCyan)
                Text(palette.invitation)
                    .font(.system(size: 26, weight: .regular, design: .serif))
                    .foregroundColor(AscendTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(palette.realmName). \(name.isEmpty ? "Welcome" : name).")
                    .font(.system(size: 12)).foregroundColor(AscendTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(1)
            Spacer(minLength: 0)
            ZStack {
                Circle().stroke(AscendTheme.metallicGold.opacity(0.18), lineWidth: 0.5).padding(16)
                Circle().stroke(AscendTheme.deepViolet.opacity(0.3), style: StrokeStyle(lineWidth: 0.5, dash: [2, 8])).padding(3)
                ElementalEmblem().padding(2)
                Image(systemName: palette.symbol).font(.system(size: 13, weight: .light))
                    .foregroundColor(AscendTheme.metallicGold).offset(y: -47)
            }
            .frame(width: 104, height: 142)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 24).fill(AscendTheme.worldIslandGradient)
                .overlay { ElementalOrnament(palette: palette).opacity(0.28).clipShape(RoundedRectangle(cornerRadius: 24)) }
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(AscendTheme.metallicGold.opacity(0.23), lineWidth: 0.7))
        }
    }
}

/// A portrait with the selected elemental emblem behind the avatar.
public struct ElementalAvatar: View {
    public let profile: AvatarProfile
    public init(profile: AvatarProfile) { self.profile = profile }
    public var body: some View {
        let skin = ["#FFDFBF", "#F3B28A", "#D18659", "#945633", "#4A2A18"]
        let hair = ["#24202B", "#885234", "#D4AF74", "#AD82C7", "#82C5D4"]
        ZStack {
            Circle().fill(AscendTheme.electricBlue.opacity(0.07))
            Circle().stroke(AscendTheme.metallicGold.opacity(0.3), lineWidth: 0.6).padding(5)
            ElementalEmblem().padding(.horizontal, 1).padding(.vertical, 8)
            Capsule().fill(Color(hex: hair[abs(profile.hairColorIndex % hair.count)]))
                .frame(width: profile.hairStyleIndex == 3 ? 19 : 26, height: profile.hairStyleIndex == 4 ? 44 : 29)
                .offset(y: -15)
            Circle().fill(Color(hex: skin[abs(profile.skinToneIndex % skin.count)]))
                .frame(width: 18, height: 20).offset(y: -19)
            GeometryReader { geometry in
                Path { path in
                    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        CGPoint(x: geometry.size.width * x, y: geometry.size.height * y)
                    }
                    path.move(to: point(0.43, 0.45))
                    path.addLine(to: point(0.57, 0.45))
                    path.addQuadCurve(to: point(0.72, 0.85), control: point(0.53, 0.6))
                    path.addQuadCurve(to: point(0.28, 0.85), control: point(0.5, 0.94))
                    path.addQuadCurve(to: point(0.43, 0.45), control: point(0.47, 0.6))
                }
                .fill(profile.outfitIndex == 2 ? AscendTheme.metallicGold : (profile.outfitIndex == 1 ? AscendTheme.deepViolet : AscendTheme.electricBlue))
            }
            Image(systemName: ElementalAppearance.shared.selected.symbol)
                .font(.system(size: 8, weight: .light)).foregroundColor(AscendTheme.backgroundDark)
                .offset(y: 7)
        }
        .accessibilityLabel("Your avatar")
    }
}

/// Original elemental linework shared by cards, realm backdrops, and navigation.
public struct ElementalOrnament: View {
    public let palette: ElementalPalette
    public init(palette: ElementalPalette) { self.palette = palette }
    public var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let ink = Color(hex: palette.secondary)
            var lines = Path()
            switch palette {
            case .mosslight:
                for side in [0.0, 1.0] {
                    let x = w * (side == 0 ? 0.08 : 0.92)
                    lines.move(to: CGPoint(x: x, y: h))
                    lines.addCurve(to: CGPoint(x: x, y: 0), control1: CGPoint(x: x - 35, y: h * 0.65), control2: CGPoint(x: x + 35, y: h * 0.3))
                    for index in 0..<6 {
                        let y = h * CGFloat(index + 1) / 7
                        let direction: CGFloat = index.isMultiple(of: 2) ? 1 : -1
                        var leaf = Path()
                        leaf.move(to: CGPoint(x: x, y: y))
                        leaf.addQuadCurve(to: CGPoint(x: x + 25 * direction, y: y - 22), control: CGPoint(x: x + 32 * direction, y: y + 3))
                        leaf.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - 2 * direction, y: y - 22))
                        context.fill(leaf, with: .color(ink.opacity(0.22)))
                        context.stroke(leaf, with: .color(ink), lineWidth: 0.7)
                    }
                }
            case .tideglass:
                for index in 0..<7 {
                    let y = h * 0.55 + CGFloat(index) * 19
                    lines.move(to: CGPoint(x: -20, y: y))
                    lines.addCurve(to: CGPoint(x: w + 20, y: y - 20), control1: CGPoint(x: w * 0.35, y: y - 65), control2: CGPoint(x: w * 0.65, y: y + 55))
                }
                for index in 0..<4 {
                    let diameter = CGFloat(24 + index * 21)
                    lines.addEllipse(in: CGRect(x: w * 0.8 - diameter / 2, y: h * 0.24 - diameter / 2, width: diameter, height: diameter))
                }
            case .quartzline:
                for index in 0..<6 {
                    let x = w * CGFloat(index + 1) / 7
                    lines.move(to: CGPoint(x: x, y: h))
                    lines.addLines([CGPoint(x: x, y: h * 0.68), CGPoint(x: x + 20, y: h * 0.68 - 20), CGPoint(x: x + 20, y: h * 0.18)])
                    lines.addEllipse(in: CGRect(x: x + 17, y: h * 0.18 - 3, width: 6, height: 6))
                }
            case .windtrace:
                for index in 0..<5 {
                    let y = h * 0.65 + CGFloat(index) * 12
                    lines.move(to: CGPoint(x: 0, y: y))
                    lines.addCurve(to: CGPoint(x: w, y: y - 30), control1: CGPoint(x: w * 0.35, y: y - 80), control2: CGPoint(x: w * 0.7, y: y + 50))
                }
                for index in 0..<9 {
                    let x = w * CGFloat(index + 1) / 10
                    let amplitude = CGFloat([12, 23, 38, 18, 29, 42, 22, 14, 30][index])
                    lines.move(to: CGPoint(x: x, y: h * 0.25 - amplitude / 2))
                    lines.addLine(to: CGPoint(x: x, y: h * 0.25 + amplitude / 2))
                }
            case .sunforge:
                let center = CGPoint(x: w * 0.83, y: h * 0.28)
                for radius in [24.0, 31, 48] {
                    lines.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                }
                for index in 0..<16 {
                    let angle = Double(index) * .pi / 8
                    lines.move(to: CGPoint(x: center.x + cos(angle) * 54, y: center.y + sin(angle) * 54))
                    lines.addLine(to: CGPoint(x: center.x + cos(angle) * 67, y: center.y + sin(angle) * 67))
                }
                lines.addArc(center: CGPoint(x: w * 0.15, y: h * 0.8), radius: 30, startAngle: .degrees(40), endAngle: .degrees(315), clockwise: false)
            case .emberwake:
                for index in 0..<5 {
                    let x = w * CGFloat(index + 1) / 6
                    lines.move(to: CGPoint(x: x, y: h + 10))
                    lines.addCurve(to: CGPoint(x: x + 12, y: h * 0.2), control1: CGPoint(x: x - 65, y: h * 0.65), control2: CGPoint(x: x + 64, y: h * 0.54))
                    lines.addCurve(to: CGPoint(x: x, y: h + 10), control1: CGPoint(x: x - 20, y: h * 0.61), control2: CGPoint(x: x + 45, y: h * 0.76))
                }
            }
            context.stroke(lines, with: .color(ink), style: StrokeStyle(lineWidth: 0.8, lineCap: .round, lineJoin: .round))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
