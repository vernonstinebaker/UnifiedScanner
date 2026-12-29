import SwiftUI
#if canImport(AppKit)
    import AppKit
#elseif canImport(UIKit)
    import UIKit
#endif

/// Adaptive Light & Dark design tokens for UnifiedScanner.
enum Theme {
    enum ColorToken: String {
        case accentPrimary
        case accentSecondary
        case accentWarn
        case accentDanger
        case accentMuted
        case bgRoot
        case bgCard
        case bgElevated
        case separator
        case textPrimary
        case textSecondary
        case textTertiary
        case statusOnline
        case statusOffline
    }

    private struct TokenSpec {
        let light: UInt32
        let lightAlpha: Double
        let dark: UInt32
        let darkAlpha: Double
    }

    private static let palette: [ColorToken: TokenSpec] = [
        .accentPrimary: .init(light: 0x0F766E, lightAlpha: 1, dark: 0x1FF0A6, darkAlpha: 1),
        .accentSecondary: .init(light: 0x0369A1, lightAlpha: 1, dark: 0x60A5FA, darkAlpha: 1),
        .accentWarn: .init(light: 0xB45309, lightAlpha: 1, dark: 0xF59E0B, darkAlpha: 1),
        .accentDanger: .init(light: 0xBE123C, lightAlpha: 1, dark: 0xF87171, darkAlpha: 1),
        .accentMuted: .init(light: 0x64748B, lightAlpha: 0.45, dark: 0x94A3B8, darkAlpha: 0.45),
        .bgRoot: .init(light: 0xF3F5F9, lightAlpha: 1, dark: 0x0F1422, darkAlpha: 1),
        .bgCard: .init(light: 0xFFFFFF, lightAlpha: 1, dark: 0x171D30, darkAlpha: 1),
        .bgElevated: .init(light: 0xE8EEF5, lightAlpha: 1, dark: 0x222A42, darkAlpha: 1),
        .separator: .init(light: 0x0F172A, lightAlpha: 0.09, dark: 0xFFFFFF, darkAlpha: 0.09),
        .textPrimary: .init(light: 0x0F172A, lightAlpha: 1, dark: 0xF8FAFC, darkAlpha: 1),
        .textSecondary: .init(light: 0x475569, lightAlpha: 1, dark: 0xCBD5E1, darkAlpha: 1),
        .textTertiary: .init(light: 0x64748B, lightAlpha: 1, dark: 0x94A3B8, darkAlpha: 1),
        .statusOnline: .init(light: 0x059669, lightAlpha: 1, dark: 0x1FF0A6, darkAlpha: 1),
        .statusOffline: .init(light: 0x94A3B8, lightAlpha: 1, dark: 0x64748B, darkAlpha: 1)
    ]

    static func color(_ token: ColorToken) -> Color {
        guard let spec = palette[token] else { return .clear }
        return adaptive(
            light: spec.light,
            lightAlpha: spec.lightAlpha,
            dark: spec.dark,
            darkAlpha: spec.darkAlpha
        )
    }

    static var windowBackground: Color {
        #if os(macOS)
            Color(nsColor: .windowBackgroundColor)
        #else
            color(.bgRoot)
        #endif
    }

    enum Spacing: CGFloat {
        case xxs = 2
        case xs = 4
        case sm = 8
        case md = 12
        case lg = 16
        case xl = 20
        case xxl = 24
        case xxxl = 32
    }

    static func space(_ spacing: Spacing) -> CGFloat { spacing.rawValue }

    enum Radius: CGFloat {
        case xs = 4
        case sm = 8
        case md = 12
        case lg = 16
        case xl = 20
    }

    static func radius(_ radius: Radius) -> CGFloat { radius.rawValue }

    enum Typography {
        static var largeTitle: Font { .system(.largeTitle, design: .rounded, weight: .bold) }
        static var title: Font { .system(.title2, design: .rounded, weight: .semibold) }
        static var headline: Font { .system(.headline, design: .rounded, weight: .semibold) }
        static var body: Font { .body }
        static var subheadline: Font { .system(.subheadline, design: .rounded, weight: .medium) }
        static var mono: Font { .system(.footnote, design: .monospaced) }
        static var monoSmall: Font { .system(.caption2, design: .monospaced) }
        static var caption: Font { .system(.caption, design: .rounded, weight: .medium) }
        static var tag: Font { .system(.caption2, design: .rounded, weight: .semibold) }
    }

    struct ServiceStyle {
        let color: Color
        let icon: String
        let label: String
    }

    private struct ServiceSpec {
        let token: ColorToken
        let icon: String
        let label: String
    }

    private static let serviceSpecs: [NetworkService.ServiceType: ServiceSpec] = [
        .http: .init(token: .accentSecondary, icon: "globe", label: "HTTP"),
        .https: .init(token: .accentPrimary, icon: "lock", label: "HTTPS"),
        .ssh: .init(token: .accentSecondary, icon: "terminal", label: "SSH"),
        .dns: .init(token: .accentSecondary, icon: "network", label: "DNS"),
        .dhcp: .init(token: .accentSecondary, icon: "arrow.triangle.2.circlepath", label: "DHCP"),
        .smb: .init(token: .accentSecondary, icon: "externaldrive.connected.to.line.below", label: "SMB"),
        .ftp: .init(token: .accentSecondary, icon: "tray.and.arrow.down", label: "FTP"),
        .vnc: .init(token: .accentSecondary, icon: "display", label: "VNC"),
        .airplay: .init(token: .accentSecondary, icon: "airplayvideo", label: "AirPlay"),
        .airplayAudio: .init(token: .accentSecondary, icon: "hifispeaker", label: "AirPlay"),
        .homekit: .init(token: .accentWarn, icon: "house", label: "HomeKit"),
        .chromecast: .init(token: .accentSecondary, icon: "tv.badge.wifi", label: "Cast"),
        .spotify: .init(token: .statusOnline, icon: "music.note", label: "Spotify"),
        .printer: .init(token: .accentSecondary, icon: "printer", label: "Print"),
        .ipp: .init(token: .accentSecondary, icon: "printer", label: "Print"),
        .telnet: .init(token: .accentWarn, icon: "chevron.left.slash.chevron.right", label: "Telnet"),
        .other: .init(token: .accentMuted, icon: "questionmark", label: "Service")
    ]

    static func style(for service: NetworkService.ServiceType) -> ServiceStyle {
        let spec = serviceSpecs[service] ?? .init(token: .accentMuted, icon: "questionmark", label: "Service")
        return ServiceStyle(color: color(spec.token), icon: spec.icon, label: spec.label)
    }

    static func discoveryStyle(for source: DiscoverySource) -> (title: String, color: Color) {
        switch source {
        case .arp: ("ARP", color(.accentPrimary))
        case .ping: ("PING", color(.accentSecondary))
        case .mdns: ("MDNS", color(.accentPrimary))
        case .ssdp: ("SSDP", color(.accentSecondary))
        case .portScan: ("SCAN", color(.accentWarn))
        case .httpProbe: ("HTTP", color(.accentSecondary))
        case .reverseDNS: ("RDNS", color(.accentMuted))
        case .manual: ("MANUAL", color(.accentMuted))
        case .unknown: ("UNKNOWN", color(.accentMuted))
        }
    }

    private static func adaptive(
        light: UInt32,
        lightAlpha: Double = 1.0,
        dark: UInt32,
        darkAlpha: Double = 1.0
    ) -> Color {
        #if canImport(AppKit)
            Color(nsColor: NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                let hex = isDark ? dark : light
                let alpha = isDark ? darkAlpha : lightAlpha
                return NSColor(
                    srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
                    green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                    blue: CGFloat(hex & 0xFF) / 255.0,
                    alpha: alpha
                )
            })
        #elseif canImport(UIKit)
            Color(uiColor: UIColor { traits in
                let isDark = traits.userInterfaceStyle == .dark
                let hex = isDark ? dark : light
                let alpha = isDark ? darkAlpha : lightAlpha
                return UIColor(
                    red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                    green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                    blue: CGFloat(hex & 0xFF) / 255.0,
                    alpha: alpha
                )
            })
        #else
            Color(
                .sRGB,
                red: Double((dark >> 16) & 0xFF) / 255.0,
                green: Double((dark >> 8) & 0xFF) / 255.0,
                blue: Double(dark & 0xFF) / 255.0,
                opacity: darkAlpha
            )
        #endif
    }
}

struct CardBackground: ViewModifier {
    var cornerRadius: CGFloat = Theme.radius(.lg)
    var isSelected = false

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.space(.md))
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.color(.bgCard))
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isSelected ? Theme.color(.accentPrimary) : Theme.color(.separator),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            }
    }
}

extension View {
    func cardStyle(cornerRadius: CGFloat = Theme.radius(.lg), isSelected: Bool = false) -> some View {
        modifier(CardBackground(cornerRadius: cornerRadius, isSelected: isSelected))
    }
}
