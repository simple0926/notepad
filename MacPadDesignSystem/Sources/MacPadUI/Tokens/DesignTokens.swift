import SwiftUI
import AppKit

/// MacPad++ Design Tokens — 方向 A × Quiet Chrome（静默原生秩序）
/// 依据：visual-direction-decision.md (DEC-004)
public struct MacPadPalette: Sendable {
    public struct RGB: Sendable, Equatable {
        public let r: Double
        public let g: Double
        public let b: Double
        public let a: Double

        public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1.0) {
            self.r = r; self.g = g; self.b = b; self.a = a
        }

        public init(hex: UInt32, alpha: Double = 1.0) {
            self.r = Double((hex >> 16) & 0xFF) / 255.0
            self.g = Double((hex >> 8) & 0xFF) / 255.0
            self.b = Double(hex & 0xFF) / 255.0
            self.a = alpha
        }

        public var color: Color {
            Color(.sRGB, red: r, green: g, blue: b, opacity: a)
        }

        /// WCAG 2.x relative luminance (for automated contrast verification)
        public var relativeLuminance: Double {
            func linear(_ c: Double) -> Double {
                c <= 0.03928 ? (c / 12.92) : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        }

        public func contrastRatio(against other: RGB) -> Double {
            let l1 = max(self.relativeLuminance, other.relativeLuminance)
            let l2 = min(self.relativeLuminance, other.relativeLuminance)
            return (l1 + 0.05) / (l2 + 0.05)
        }
    }

    // Quiet Chrome Surface Hierarchy (Canvas brightest/highest contrast; chrome recedes)
    public let canvasBg: RGB
    public let chromeBg: RGB
    public let gutterBg: RGB
    public let statusBg: RGB
    public let tabActiveBg: RGB
    public let tabHoverBg: RGB
    public let overlayBg: RGB
    public let inputBg: RGB
    public let activeLineBg: RGB
    public let hairline: RGB

    // Text Hierarchy
    public let textPrimary: RGB
    public let textSecondary: RGB
    public let textMuted: RGB
    public let gutterText: RGB

    // Semantic Accent & Feedback (Strictly restrained)
    public let accent: RGB
    public let accentSoft: RGB
    public let danger: RGB
    public let warning: RGB
    public let success: RGB

    // Syntax Highlighting & Search Matches
    public let synKey: RGB
    public let synString: RGB
    public let synNumber: RGB
    public let synKeyword: RGB
    public let synComment: RGB
    public let synError: RGB
    public let synWarn: RGB
    public let matchBg: RGB
    public let matchCurrentBg: RGB

    public static let light = MacPadPalette(
        canvasBg: RGB(hex: 0xFFFFFF),
        chromeBg: RGB(hex: 0xF4F5F7),
        gutterBg: RGB(hex: 0xFAFAFB),
        statusBg: RGB(hex: 0xF4F5F7),
        tabActiveBg: RGB(hex: 0xFFFFFF),
        tabHoverBg: RGB(0, 0, 0, 0.045),
        overlayBg: RGB(hex: 0xFFFFFF, alpha: 0.96),
        inputBg: RGB(hex: 0xFFFFFF),
        activeLineBg: RGB(hex: 0x007AFF, alpha: 0.055),
        hairline: RGB(0, 0, 0, 0.08),
        textPrimary: RGB(hex: 0x1D1D1F),
        textSecondary: RGB(hex: 0x5A5A60),
        textMuted: RGB(hex: 0x76767C),
        gutterText: RGB(hex: 0x86868B),
        accent: RGB(hex: 0x007AFF),
        accentSoft: RGB(hex: 0x007AFF, alpha: 0.13),
        danger: RGB(hex: 0xD70015),
        warning: RGB(hex: 0xB35900),
        success: RGB(hex: 0x1E8E3E),
        synKey: RGB(hex: 0x0550AE),
        synString: RGB(hex: 0x0A7B34),
        synNumber: RGB(hex: 0x953800),
        synKeyword: RGB(hex: 0x8250DF),
        synComment: RGB(hex: 0x6E7781),
        synError: RGB(hex: 0xCF222E),
        synWarn: RGB(hex: 0xB35900),
        matchBg: RGB(hex: 0xFFD60A, alpha: 0.42),
        matchCurrentBg: RGB(hex: 0xFF9500, alpha: 0.58)
    )

    public static let dark = MacPadPalette(
        canvasBg: RGB(hex: 0x1E1F22),
        chromeBg: RGB(hex: 0x26282E),
        gutterBg: RGB(hex: 0x1A1B1E),
        statusBg: RGB(hex: 0x26282E),
        tabActiveBg: RGB(hex: 0x1E1F22),
        tabHoverBg: RGB(1, 1, 1, 0.06),
        overlayBg: RGB(hex: 0x282A30, alpha: 0.96),
        inputBg: RGB(hex: 0x1A1B1E),
        activeLineBg: RGB(hex: 0x0A84FF, alpha: 0.12),
        hairline: RGB(1, 1, 1, 0.08),
        textPrimary: RGB(hex: 0xF5F5F7),
        textSecondary: RGB(hex: 0xA8A8AE),
        textMuted: RGB(hex: 0x8E8E93),
        gutterText: RGB(hex: 0x7A7D85),
        accent: RGB(hex: 0x0A84FF),
        accentSoft: RGB(hex: 0x0A84FF, alpha: 0.22),
        danger: RGB(hex: 0xFF6961),
        warning: RGB(hex: 0xF0B72F),
        success: RGB(hex: 0x32D74B),
        synKey: RGB(hex: 0x79C0FF),
        synString: RGB(hex: 0x7EE787),
        synNumber: RGB(hex: 0xFFA657),
        synKeyword: RGB(hex: 0xD2A8FF),
        synComment: RGB(hex: 0x8B949E),
        synError: RGB(hex: 0xFF7B72),
        synWarn: RGB(hex: 0xF0B72F),
        matchBg: RGB(hex: 0xFFD60A, alpha: 0.26),
        matchCurrentBg: RGB(hex: 0xFF9F0A, alpha: 0.54)
    )

    public static func resolved(for scheme: ColorScheme) -> MacPadPalette {
        scheme == .dark ? .dark : .light
    }
}

public enum MacPadMetrics {
    // Radii
    public static let windowRadius: CGFloat = 12
    public static let overlayRadius: CGFloat = 10
    public static let tabRadius: CGFloat = 7
    public static let controlRadius: CGFloat = 6

    // Heights & Sizes
    public static let tabBarHeight: CGFloat = 36
    public static let tabHeight: CGFloat = 26
    public static let tabMinWidth: CGFloat = 84
    public static let tabMaxWidth: CGFloat = 200
    public static let statusBarHeight: CGFloat = 24
    public static let gutterMinWidth: CGFloat = 46
    public static let findOverlayWidth: CGFloat = 380

    // Spacing
    public static let spaceXS: CGFloat = 4
    public static let spaceSM: CGFloat = 8
    public static let spaceMD: CGFloat = 12
    public static let spaceLG: CGFloat = 16

    // Typography
    public static let uiControlSize: CGFloat = 12
    public static let uiStatusSize: CGFloat = 11
    public static let codeDefaultSize: CGFloat = 13
    public static let codeLineHeight: CGFloat = 21

    // Motion
    public static let panelAnimationDuration: Double = 0.15
}

public enum DocumentTabState: String, CaseIterable, Sendable {
    case unsavedEmpty = "STATE-001"
    case unsavedDraft = "STATE-002"
    case fileClean = "STATE-003"
    case fileDirty = "STATE-004"
    case externalConflict = "STATE-005"
    case closed = "STATE-006"

    public var showsDirtyDot: Bool {
        self == .unsavedDraft || self == .fileDirty
    }

    public var requiresCloseConfirmation: Bool {
        self == .unsavedDraft || self == .fileDirty
    }
}

public struct QuietTabItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var filePath: String?
    public var state: DocumentTabState
    public var language: String
    public var encoding: String
    public var eol: String

    public init(
        id: UUID = UUID(),
        title: String,
        filePath: String? = nil,
        state: DocumentTabState = .unsavedEmpty,
        language: String = "Plain Text",
        encoding: String = "UTF-8",
        eol: String = "LF"
    ) {
        self.id = id
        self.title = title
        self.filePath = filePath
        self.state = state
        self.language = language
        self.encoding = encoding
        self.eol = eol
    }
}
