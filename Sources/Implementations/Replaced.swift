// The implementations these replaced, kept so the comparisons are runnable rather than asserted.
// `Foundation` here is deliberate: these are the baselines, not shipping code.

import Foundation

public enum Replaced {
    /// Integer scaling, the original `foundationEssentialsFixedDecimalString`.
    /// Traps for magnitudes that leave `UInt64` once scaled, so callers must guard.
    public static func decimalByIntegerScaling(_ value: Double, fractionDigits: Int) -> String {
        if value.isNaN { return "nan" }
        if value == .infinity { return "inf" }
        if value == -.infinity { return "-inf" }
        var scale = 1
        for _ in 0 ..< fractionDigits { scale *= 10 }
        let isNegative = value < 0
        let scaled = (Swift.abs(value) * Double(scale)).rounded()
        let scaledInteger = UInt64(scaled)
        let whole = scaledInteger / UInt64(scale)
        guard fractionDigits > 0 else { return (isNegative ? "-" : "") + String(whole) }
        let fraction = scaledInteger % UInt64(scale)
        var fractionString = String(fraction)
        if fractionString.count < fractionDigits {
            fractionString = String(repeating: "0", count: fractionDigits - fractionString.count) + fractionString
        }
        return (isNegative ? "-" : "") + String(whole) + "." + fractionString
    }

    /// Rebuilt the digit tables per call, as `[Character]`, and appended to a `String`.
    public static func seqHexBeforeHoisting<S: Sequence>(_ bytes: S) -> String where S.Element == UInt8 {
        let digits = Array("0123456789abcdef")
        var result = ""
        result.reserveCapacity(bytes.underestimatedCount * 2)
        for byte in bytes {
            result.append(digits[Int(byte >> 4)])
            result.append(digits[Int(byte & 0x0F)])
        }
        return result
    }

    /// No `magnitude`, no carry after rounding.
    public static func byteCountBeforeFixes<T: BinaryInteger>(_ value: T) -> String {
        let units = ["bytes", "KB", "MB", "GB", "TB"]
        var amount = Double(value)
        var unitIndex = 0
        while amount >= 1024, unitIndex < units.count - 1 {
            amount /= 1024
            unitIndex += 1
        }
        let roundedAmount = (amount * 100).rounded() / 100
        return "\(roundedAmount) \(units[unitIndex])"
    }

    // Foundation spellings each shim stands in for.
    public static func hexViaStringFormat(_ byte: UInt8, uppercase: Bool = true) -> String {
        uppercase ? String(format: "%02X", byte) : String(format: "%02hhx", byte)
    }

    public static func seqHexViaStringFormat<S: Sequence>(_ bytes: S) -> String where S.Element == UInt8 {
        bytes.map { String(format: "%02hhx", $0) }.joined()
    }

    public static func decimalViaStringFormat(_ value: Double, fractionDigits: Int) -> String {
        String(format: "%.\(fractionDigits)f", value)
    }
}
