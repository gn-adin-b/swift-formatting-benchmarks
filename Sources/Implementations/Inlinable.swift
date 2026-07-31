// Same body as `Shipped.seqHex`, but `@inlinable` so callers in other modules can specialize it.
// The difference between the two is cross-module generic specialization, nothing else.

public enum InlinableShipped {
    @usableFromInline static let lowercaseHexDigits: [UInt8] = Array("0123456789abcdef".utf8)
    @usableFromInline static let uppercaseHexDigits: [UInt8] = Array("0123456789ABCDEF".utf8)

    @inlinable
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
}
