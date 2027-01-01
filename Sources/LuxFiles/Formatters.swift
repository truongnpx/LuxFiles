import Foundation

enum Fmt {
    /// Formats a byte count using decimal units, the way Finder and Windows do.
    static func bytes(_ value: Int64, decimals: Bool = true) -> String {
        let clamped = max(0, value)
        if clamped < 1000 { return "\(clamped) bytes" }
        let units = ["KB", "MB", "GB", "TB", "PB"]
        var amount = Double(clamped)
        var index = -1
        while amount >= 1000 && index < units.count - 1 {
            amount /= 1000
            index += 1
        }
        if !decimals {
            return "\(Int(amount.rounded())) \(units[index])"
        }
        let number: String
        if amount >= 100 {
            number = String(format: "%.0f", amount)
        } else if amount >= 10 {
            number = String(format: "%.1f", amount)
        } else {
            number = String(format: "%.2f", amount)
        }
        return "\(number) \(units[index])"
    }

    static func compactBytes(_ value: Int64) -> String {
        bytes(value, decimals: false)
    }

    /// "13 GB", "0.99 GB" — used in tight spaces
    static func freeShort(_ value: Int64) -> String {
        bytes(value, decimals: true)
    }

    private static let listDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.setLocalizedDateFormatFromTemplate("yMMMdjm")
        return formatter
    }()

    static func listDate(_ date: Date) -> String {
        listDateFormatter.string(from: date)
    }

    static func percent(_ fraction: Double) -> String {
        "\(Int((min(1, max(0, fraction)) * 100).rounded()))%"
    }

    static func itemCount(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count) items"
    }

    static func driveCount(_ count: Int) -> String {
        count == 1 ? "1 drive" : "\(count) drives"
    }
}
