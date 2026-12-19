import SwiftUI

// Gemeinsame Farben und Symbole, damit alle Ansichten dieselbe Sprache sprechen.
// Es werden nur System- und Asset-Farben verwendet, die sich automatisch an Hell/Dunkel anpassen.

extension SyncDataType {
    var tint: Color {
        switch self {
        case .glucose: .red
        case .carbohydrates: .orange
        case .bolusInsulin: .teal
        case .basalInsulin: .cyan
        }
    }
}

extension SyncLogLevel {
    var symbolName: String {
        switch self {
        case .info: "info.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.octagon.fill"
        }
    }

    var tint: Color {
        switch self {
        case .info: .secondary
        case .warning: .orange
        case .error: .red
        }
    }
}

extension SyncRunStatus {
    var title: String {
        switch self {
        case .success: "Erfolgreich"
        case .partial: "Teilweise"
        case .failed: "Fehlgeschlagen"
        case .deferred: "Verschoben"
        case .skipped: "Übersprungen"
        }
    }

    var symbolName: String {
        switch self {
        case .success: "checkmark.circle.fill"
        case .partial: "exclamationmark.circle.fill"
        case .failed: "xmark.circle.fill"
        case .deferred: "lock.circle.fill"
        case .skipped: "forward.circle.fill"
        }
    }

    /// Kurze Erklärung für Status, die nicht selbsterklärend sind.
    var hint: String? {
        switch self {
        case .deferred:
            "Das iPhone war gesperrt, Health-Daten waren deshalb geschützt. Der nächste Lauf holt alles nach."
        case .partial:
            "Einige Einträge konnten nicht übertragen werden. Details im Protokoll."
        case .failed:
            "Details im Protokoll."
        case .success, .skipped:
            nil
        }
    }

    var tint: Color {
        switch self {
        case .success: .green
        case .partial, .deferred: .orange
        case .failed: .red
        case .skipped: .secondary
        }
    }
}

/// Symbol in einem farbigen, abgerundeten Quadrat, wie in den iOS-Einstellungen.
struct SettingsIcon: View {
    let systemName: String
    let tint: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .accessibilityHidden(true)
    }
}
