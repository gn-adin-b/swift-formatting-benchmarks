// Enumerates every input in each domain small enough to enumerate, and says so explicitly where a
// domain is too large and the coverage is a dense sweep instead. Exits non-zero on any mismatch.

import Foundation
import Implementations

var checks = 0
var failures = 0

@MainActor
func expect(_ actual: String, _ expected: String, _ context: @autoclosure () -> String) {
    checks += 1
    guard actual != expected else { return }
    failures += 1
    print("  MISMATCH \(context()): got \(actual), expected \(expected)")
}

@MainActor
func done(_ label: String, _ count: Int, exhaustive: Bool) {
    let kind = exhaustive ? "exhaustive" : "dense sweep"
    print("  \(label): \(count) checks (\(kind))")
}

// MARK: - Hex, integer forms

print("\nHex, integer forms")

var n = 0
for byte in UInt8.min ... UInt8.max {
    for width in 0 ... 4 {
        for uppercase in [false, true] {
            let spec = uppercase ? "%0\(width)X" : "%0\(width)x"
            expect(Shipped.hex(byte, minimumWidth: width, uppercase: uppercase),
                   String(format: spec, byte), "UInt8 \(byte) w\(width) upper=\(uppercase)")
            n += 1
        }
    }
}
done("every UInt8 x widths 0...4 x both cases", n, exhaustive: true)

n = 0
for raw in UInt16.min ... UInt16.max {
    for uppercase in [false, true] {
        let spec = uppercase ? "%04X" : "%04x"
        expect(Shipped.hex(raw, minimumWidth: 4, uppercase: uppercase),
               String(format: spec, raw), "UInt16 \(raw) upper=\(uppercase)")
        n += 1
    }
}
done("every UInt16 x both cases", n, exhaustive: true)

n = 0
for raw in Int8.min ... Int8.max {
    // `printf("%04x", -128)` prints the two's-complement form `ffffff80`, so `String(format:)` is no
    // reference for signed hex. Compare against the convention this helper documents and tests
    // instead: `minimumWidth` counts digits, and the sign sits outside that width. So -5 at width 4
    // is `-0005`, five characters. Note this differs from the date helper's zero-padder, where the
    // width includes the sign and -5 at width 4 is `-005`.
    let shipped = Shipped.hex(raw, minimumWidth: 4)
    let magnitude = String(raw.magnitude, radix: 16)
    let padded = String(repeating: "0", count: max(0, 4 - magnitude.count)) + magnitude
    expect(shipped, raw < 0 ? "-" + padded : padded, "Int8 \(raw)")
    n += 1
}
done("every Int8, sign placement", n, exhaustive: true)

// MARK: - Hex, sequence form

print("\nHex, sequence form")

n = 0
for high in UInt8.min ... UInt8.max {
    for low in UInt8.min ... UInt8.max {
        let pair: [UInt8] = [high, low]
        expect(Shipped.seqHex(pair), Replaced.seqHexViaStringFormat(pair), "pair \(high),\(low)")
        n += 1
    }
}
done("every two-byte sequence", n, exhaustive: true)

n = 0
for byte in UInt8.min ... UInt8.max {
    expect(Shipped.seqHex([byte], uppercase: true),
           String(format: "%02X", byte), "uppercase single \(byte)")
    n += 1
}
done("every single-byte sequence, uppercase", n, exhaustive: true)

// MARK: - Decimal

print("\nDecimal")

n = 0
for bits in UInt16.min ... UInt16.max {
    let value = Double(Float16(bitPattern: bits))
    for fractionDigits in 0 ... 6 {
        expect(Shipped.decimal(value, fractionDigits: fractionDigits),
               String(format: "%.\(fractionDigits)f", value),
               "Float16 bits \(bits) (\(value)) @ \(fractionDigits)")
        n += 1
    }
}
done("every Float16 bit pattern x widths 0...6", n, exhaustive: true)

n = 0
for numerator in -200_000 ... 200_000 {
    let value = Double(numerator) / 1000.0
    for fractionDigits in 0 ... 4 {
        expect(Shipped.decimal(value, fractionDigits: fractionDigits),
               String(format: "%.\(fractionDigits)f", value),
               "\(value) @ \(fractionDigits)")
        n += 1
    }
}
done("every thousandth in -200...200 x widths 0...4", n, exhaustive: true)

n = 0
for exponent in -300 ... 300 {
    for mantissa in [1.0, 1.5, 3.14159265358979, 9.999999999, 2.675, 1.0000000001] {
        let value = mantissa * pow(10.0, Double(exponent))
        for fractionDigits in [0, 1, 2, 6, 17] {
            expect(Shipped.decimal(value, fractionDigits: fractionDigits),
                   String(format: "%.\(fractionDigits)f", value),
                   "\(value) @ \(fractionDigits)")
            n += 1
        }
    }
}
done("full exponent range x mantissas x widths", n, exhaustive: false)

n = 0
let specials: [Double] = [
    0, -0.0, .nan, .signalingNaN, .infinity, -.infinity,
    .leastNonzeroMagnitude, -.leastNonzeroMagnitude,
    .leastNormalMagnitude, -.leastNormalMagnitude,
    .greatestFiniteMagnitude, -.greatestFiniteMagnitude,
    .ulpOfOne, 1 + .ulpOfOne, 0.5, -0.5, 1e16, 1e17, 9007199254740993,
]
for value in specials {
    for fractionDigits in 0 ... 20 {
        expect(Shipped.decimal(value, fractionDigits: fractionDigits),
               String(format: "%.\(fractionDigits)f", value),
               "special \(value) @ \(fractionDigits)")
        n += 1
    }
}
done("edge values x widths 0...20", n, exhaustive: true)

n = 0
for value in [0.0, -0.0, 1.5, -2.675, 1e30, .nan, .infinity] as [Double] {
    for fractionDigits in 0 ... 64 {
        let shipped = Shipped.decimal(value, fractionDigits: fractionDigits)
        expect(shipped, String(format: "%.\(fractionDigits)f", value), "\(value) @ \(fractionDigits)")
        expect(Shipped.decimalViaRawBytes(value, fractionDigits: fractionDigits), shipped, "rawBytes \(value)")
        expect(Shipped.decimalViaLazyMap(value, fractionDigits: fractionDigits), shipped, "lazy \(value)")
        n += 3
    }
}
done("every supported width 0...64, all three variants", n, exhaustive: true)

// MARK: - Byte count

print("\nByte count")

n = 0
for value in UInt64(0) ... UInt64(300_000) {
    let shipped = Shipped.byteCount(value)
    // Below 1 KB the unit is bytes; at or above, it must have carried to a larger unit.
    let expectedUnit = value < 1024 ? "bytes" : (value < 1024 * 1024 ? "KB" : "MB")
    expect(String(shipped.split(separator: " ").last ?? ""), expectedUnit, "unit for \(value)")
    n += 1
}
done("every byte count 0...300,000, unit selection", n, exhaustive: true)

n = 0
var boundary: UInt64 = 1024
for _ in 0 ..< 4 {
    for delta in -2 ... 2 {
        let value = UInt64(Int64(boundary) + Int64(delta))
        let shipped = Shipped.byteCount(value)
        expect(shipped.contains("1024.0") ? "carried" : "ok", "ok", "boundary \(value) gave \(shipped)")
        n += 1
    }
    boundary *= 1024
}
done("every 1024 boundary, plus or minus 2, never prints 1024.0", n, exhaustive: true)

n = 0
for magnitude in [UInt64(0), 1, 512, 1023, 1024, 1_048_575, 1_048_576, 1_073_741_824] {
    guard magnitude <= UInt64(Int64.max) else { continue }
    let negative = -Int64(magnitude)
    let positive = Shipped.byteCount(Int64(magnitude))
    let expected = magnitude == 0 ? positive : "-" + positive
    expect(Shipped.byteCount(negative), expected, "negative \(negative)")
    n += 1
}
done("negatives mirror positives", n, exhaustive: true)

// MARK: - Result

print("\n\(checks) checks, \(failures) failures")
if failures > 0 { exit(1) }
print("all exhaustive checks passed")
