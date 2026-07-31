import Foundation
import Implementations

print("200,000 iterations per row after a 5,000 iteration warm-up, inputs varied per iteration.")
print("Each block is repeated 3 times, because ordering and thermal effects move these numbers.\n")

func block(_ title: String, _ rows: [(String, (Int) -> Int)], baseline: String? = nil) {
    print(title)
    for round in 1 ... 3 {
        let timings = rows.map { measure($0.0, $0.1) }
        print("  round \(round):")
        report(timings, baseline: baseline)
    }
    print("")
}

block("64 bytes to hex: does the cross-module generic specialize?", [
    ("map { String(format:) }.joined()", { i in Replaced.seqHexViaStringFormat(Inputs.payloads[i & 63]).utf8.count }),
    ("cross-module generic (as shipped)", { i in Shipped.seqHex(Inputs.payloads[i & 63]).utf8.count }),
    ("same body, @inlinable", { i in InlinableShipped.seqHex(Inputs.payloads[i & 63]).utf8.count }),
    ("before hoisting the tables", { i in Replaced.seqHexBeforeHoisting(Inputs.payloads[i & 63]).utf8.count }),
], baseline: "map { String(format:) }.joined()")

block("Double to two fraction digits", [
    ("String(format:)", { i in Replaced.decimalViaStringFormat(Inputs.doubles[i & 1023], fractionDigits: 2).utf8.count }),
    ("shipped (vsnprintf)", { i in Shipped.decimal(Inputs.doubles[i & 1023], fractionDigits: 2).utf8.count }),
    ("withUnsafeBytes variant", { i in Shipped.decimalViaRawBytes(Inputs.doubles[i & 1023], fractionDigits: 2).utf8.count }),
    (".lazy.map variant", { i in Shipped.decimalViaLazyMap(Inputs.doubles[i & 1023], fractionDigits: 2).utf8.count }),
], baseline: "String(format:)")

block("One byte to two hex digits", [
    ("String(format:)", { i in Replaced.hexViaStringFormat(Inputs.bytes[i & 1023], uppercase: true).utf8.count }),
    ("shipped", { i in Shipped.hex(Inputs.bytes[i & 1023], minimumWidth: 2, uppercase: true).utf8.count }),
], baseline: "String(format:)")

block("String(format:) fixed overhead", [
    ("String(format: \"%d\", 7)", { _ in String(format: "%d", 7).utf8.count }),
    ("NSString(format:), no bridge back", { i in NSString(format: "%.2f", Inputs.doubles[i & 1023]).length }),
    ("raw vsnprintf, reused buffer", { i in
        var scratch = [CChar](repeating: 0, count: 322)
        return Int(withVaList([Int32(2), Inputs.doubles[i & 1023]]) { vsnprintf(&scratch, 322, "%.*f", $0) })
    }),
])
