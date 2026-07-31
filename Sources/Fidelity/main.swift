// Exhaustive parity checks against the Foundation APIs the shims replace.
// Exits non-zero on any mismatch, so this doubles as a check rather than a printout.

import Foundation
import Implementations

var failures = 0
var checks = 0

/// Mismatches are capped so one systematic break cannot bury the report, but the cap announces
/// itself: a truncated list that looks complete is worse than a long one.
let maxReportedFailures = 20

@MainActor
func expect(_ actual: String, _ expected: String, _ context: @autoclosure () -> String) {
    checks += 1
    guard actual != expected else { return }
    failures += 1
    if failures <= maxReportedFailures {
        print("  MISMATCH \(context()): got \(actual), expected \(expected)")
    } else if failures == maxReportedFailures + 1 {
        print("  ... more mismatches beyond the first \(maxReportedFailures); count follows at the end")
    }
}

func section(_ title: String) { print("\n\(title)") }

// MARK: - Hex

section("Hex: every byte value against String(format:), both cases, both forms")
for byte in UInt8.min ... UInt8.max {
    expect(Shipped.hex(byte, minimumWidth: 2, uppercase: true),
           Replaced.hexViaStringFormat(byte, uppercase: true), "uppercase \(byte)")
    expect(Shipped.seqHex([byte]),
           Replaced.hexViaStringFormat(byte, uppercase: false), "lowercase \(byte)")
}
print("  256 values x 2 cases checked")

section("Hex: whole sequences")
for payload in Inputs.payloads {
    expect(Shipped.seqHex(payload), Replaced.seqHexViaStringFormat(payload), "payload")
}
print("  \(Inputs.payloads.count) payloads of 64 bytes checked")

section("Hex: the hoisted tables did not change output")
for payload in Inputs.payloads {
    expect(Shipped.seqHex(payload), Replaced.seqHexBeforeHoisting(payload), "hoisting parity")
}
print("  identical to the pre-hoist implementation")

// MARK: - Decimal

section("Decimal: sweep against String(format:)")
var sweep = 0
for fractionDigits in 0 ... 5 {
    for numerator in stride(from: -30_000, through: 30_000, by: 7) {
        let value = Double(numerator) / 700.0
        expect(Shipped.decimal(value, fractionDigits: fractionDigits),
               Replaced.decimalViaStringFormat(value, fractionDigits: fractionDigits),
               "\(value) @ \(fractionDigits)")
        sweep += 1
    }
}
print("  \(sweep) value and width combinations checked")

section("Decimal: values where integer scaling disagreed with String(format:)")
// Each row is (value, fractionDigits, what integer scaling produced).
let divergences: [(Double, Int, String)] = [
    (0.5, 0, "1"), (2.5, 0, "3"), (-24.5, 0, "-25"),
    (0.125, 2, "0.13"), (2.675, 2, "2.68"), (0.0625, 3, "0.063"), (-0.0, 2, "0.00"),
]
for (value, fractionDigits, scaledResult) in divergences {
    let shipped = Shipped.decimal(value, fractionDigits: fractionDigits)
    let foundation = Replaced.decimalViaStringFormat(value, fractionDigits: fractionDigits)
    let scaled = Replaced.decimalByIntegerScaling(value, fractionDigits: fractionDigits)
    expect(shipped, foundation, "\(value) @ \(fractionDigits)")
    checks += 1
    if scaled != scaledResult {
        failures += 1
        print("  UNEXPECTED: scaling gave \(scaled) for \(value), documented as \(scaledResult)")
    }
    print("  \(value) @ \(fractionDigits): shipped \(shipped), Foundation \(foundation), scaling \(scaled)")
}

section("Decimal: how often the two disagree over the sweep")
var mismatched = 0, compared = 0
for fractionDigits in 0 ... 4 {
    for numerator in -20_000 ... 20_000 {
        let value = Double(numerator) / 800.0
        compared += 1
        if Replaced.decimalByIntegerScaling(value, fractionDigits: fractionDigits)
            != Replaced.decimalViaStringFormat(value, fractionDigits: fractionDigits) {
            mismatched += 1
        }
    }
}
let percent = (Double(mismatched) / Double(compared) * 1000).rounded() / 10
print("  integer scaling differs from String(format:) in \(mismatched) of \(compared) cases (\(percent)%)")

section("Decimal: magnitudes that made integer scaling trap")
// UInt64(1e30 * 100) is out of range, so the scaling version crashed here rather than returning.
print("  1e30 @ 2 -> \(Shipped.decimal(1e30, fractionDigits: 2))")
expect(Shipped.decimal(1e30, fractionDigits: 2),
       Replaced.decimalViaStringFormat(1e30, fractionDigits: 2), "1e30")

section("Decimal: non-finite values come from printf")
for (value, name) in [(Double.nan, "nan"), (.infinity, "inf"), (-.infinity, "-inf")] {
    print("  \(name) -> \(Shipped.decimal(value, fractionDigits: 2))")
}

section("Decimal: the .lazy and raw-bytes variants agree with the shipped one")
for value in Inputs.doubles {
    expect(Shipped.decimalViaLazyMap(value, fractionDigits: 2),
           Shipped.decimal(value, fractionDigits: 2), "lazy \(value)")
    expect(Shipped.decimalViaRawBytes(value, fractionDigits: 2),
           Shipped.decimal(value, fractionDigits: 2), "rawBytes \(value)")
}
print("  \(Inputs.doubles.count) values checked per variant")

// MARK: - Byte count

section("Byte count: bugs the fixes addressed")
let rollovers: [(UInt64, String)] = [
    (1_048_575, "1.0 MB"), (1_073_741_823, "1.0 GB"), (1_099_511_627_775, "1.0 TB"),
]
for (value, expected) in rollovers {
    expect(Shipped.byteCount(value), expected, "rollover \(value)")
    print("  \(value): now \(Shipped.byteCount(value)), was \(Replaced.byteCountBeforeFixes(value))")
}
let negatives: [(Int, String)] = [(-1024, "-1.0 KB"), (-1_048_576, "-1.0 MB"), (-512, "-512.0 bytes")]
for (value, expected) in negatives {
    expect(Shipped.byteCount(value), expected, "negative \(value)")
    print("  \(value): now \(Shipped.byteCount(value)), was \(Replaced.byteCountBeforeFixes(value))")
}

// MARK: - Result

print("\n\(checks) checks, \(failures) failures")
if failures > maxReportedFailures {
    print("\(failures - maxReportedFailures) mismatches were not printed")
}
if failures > 0 { exit(1) }
print("all fidelity checks passed")
