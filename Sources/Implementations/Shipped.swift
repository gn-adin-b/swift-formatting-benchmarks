// The replacements under test. Only libc is imported here, matching a package that compiles
// against FoundationEssentials and so cannot reach Foundation's formatters.

#if canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Android)
import Android
#else
#error("Unsupported runtime")
#endif

public enum Shipped {
    public static func hex<T: BinaryInteger>(_ value: T, minimumWidth: Int = 0, uppercase: Bool = false) -> String {
        let rawValue = String(value, radix: 16, uppercase: uppercase)
        let isNegative = rawValue.first == "-"
        let digitCount = isNegative ? rawValue.count - 1 : rawValue.count
        guard minimumWidth > digitCount else { return rawValue }
        let padding = String(repeating: "0", count: minimumWidth - digitCount)
        return isNegative ? "-" + padding + rawValue.dropFirst() : padding + rawValue
    }

    static let lowercaseHexDigits: [UInt8] = Array("0123456789abcdef".utf8)
    static let uppercaseHexDigits: [UInt8] = Array("0123456789ABCDEF".utf8)

    public static func seqHex<S: Sequence>(_ bytes: S, uppercase: Bool = false) -> String
    where S.Element == UInt8 {
        let digits = uppercase ? uppercaseHexDigits : lowercaseHexDigits
        var result = [UInt8]()
        result.reserveCapacity(bytes.underestimatedCount * 2)
        for byte in bytes {
            result.append(digits[Int(byte >> 4)])
            result.append(digits[Int(byte & 0x0F)])
        }
        return String(decoding: result, as: UTF8.self)
    }

    public static func decimal(_ value: Double, fractionDigits: Int) -> String {
        precondition(fractionDigits >= 0)
        precondition(fractionDigits <= 64)
        var buffer = [CChar](repeating: 0, count: 320 + fractionDigits)
        let written = withVaList([Int32(fractionDigits), value]) { arguments in
            vsnprintf(&buffer, buffer.count, "%.*f", arguments)
        }
        precondition(written >= 0 && written < buffer.count)
        return String(decoding: buffer.prefix(Int(written)).map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    /// Variant discussed in review: reinterprets the bytes instead of converting them.
    public static func decimalViaRawBytes(_ value: Double, fractionDigits: Int) -> String {
        var buffer = [CChar](repeating: 0, count: 320 + fractionDigits)
        let written = withVaList([Int32(fractionDigits), value]) { arguments in
            vsnprintf(&buffer, buffer.count, "%.*f", arguments)
        }
        precondition(written >= 0 && written < buffer.count)
        return buffer.withUnsafeBytes { String(decoding: $0.prefix(Int(written)), as: UTF8.self) }
    }

    /// Variant discussed in review: `.lazy` to avoid the intermediate array.
    public static func decimalViaLazyMap(_ value: Double, fractionDigits: Int) -> String {
        var buffer = [CChar](repeating: 0, count: 320 + fractionDigits)
        let written = withVaList([Int32(fractionDigits), value]) { arguments in
            vsnprintf(&buffer, buffer.count, "%.*f", arguments)
        }
        precondition(written >= 0 && written < buffer.count)
        return String(decoding: buffer.prefix(Int(written)).lazy.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    public static func byteCount<T: BinaryInteger>(_ value: T) -> String {
        let units = ["bytes", "KB", "MB", "GB", "TB"]
        let isNegative = value < 0
        var amount = Double(value.magnitude)
        var unitIndex = 0
        while amount >= 1024, unitIndex < units.count - 1 {
            amount /= 1024
            unitIndex += 1
        }
        var roundedAmount = (amount * 100).rounded() / 100
        if roundedAmount >= 1024, unitIndex < units.count - 1 {
            roundedAmount /= 1024
            unitIndex += 1
        }
        return "\(isNegative ? "-" : "")\(roundedAmount) \(units[unitIndex])"
    }
}
