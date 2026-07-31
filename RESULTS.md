# Results

Verbatim output on an Apple silicon Mac, release build. Regenerate with:

```bash
swift run -c release Fidelity
swift run -c release Exhaustive
swift run -c release Benchmarks
```

## Fidelity

```

Hex: every byte value against String(format:), both cases, both forms
  256 values x 2 cases checked

Hex: whole sequences
  64 payloads of 64 bytes checked

Hex: the hoisted tables did not change output
  identical to the pre-hoist implementation

Decimal: sweep against String(format:)
  51432 value and width combinations checked

Decimal: values where integer scaling disagreed with String(format:)
  0.5 @ 0: shipped 0, Foundation 0, scaling 1
  2.5 @ 0: shipped 2, Foundation 2, scaling 3
  -24.5 @ 0: shipped -24, Foundation -24, scaling -25
  0.125 @ 2: shipped 0.12, Foundation 0.12, scaling 0.13
  2.675 @ 2: shipped 2.67, Foundation 2.67, scaling 2.68
  0.0625 @ 3: shipped 0.062, Foundation 0.062, scaling 0.063
  -0.0 @ 2: shipped -0.00, Foundation -0.00, scaling 0.00

Decimal: how often the two disagree over the sweep
  integer scaling differs from String(format:) in 16186 of 200005 cases (8.1%)

Decimal: magnitudes that made integer scaling trap
  1e30 @ 2 -> 1000000000000000019884624838656.00

Decimal: non-finite values come from printf
  nan -> nan
  inf -> inf
  -inf -> -inf

Decimal: the .lazy and raw-bytes variants agree with the shipped one
  1024 values checked per variant

Byte count: bugs the fixes addressed
  1048575: now 1.0 MB, was 1024.0 KB
  1073741823: now 1.0 GB, was 1024.0 MB
  1099511627775: now 1.0 TB, was 1024.0 GB
  -1024: now -1.0 KB, was -1024.0 bytes
  -1048576: now -1.0 MB, was -1048576.0 bytes
  -512: now -512.0 bytes, was -512.0 bytes

54141 checks, 0 failures
all fidelity checks passed
```

## Exhaustive

```

Hex, integer forms
  every UInt8 x widths 0...4 x both cases: 2560 checks (exhaustive)
  every UInt16 x both cases: 131072 checks (exhaustive)
  every Int8, sign placement: 256 checks (exhaustive)

Hex, sequence form
  every two-byte sequence: 65536 checks (exhaustive)
  every single-byte sequence, uppercase: 256 checks (exhaustive)

Decimal
  every Float16 bit pattern x widths 0...6: 458752 checks (exhaustive)
  every thousandth in -200...200 x widths 0...4: 2000005 checks (exhaustive)
  full exponent range x mantissas x widths: 18030 checks (dense sweep)
  edge values x widths 0...20: 399 checks (exhaustive)
  every supported width 0...64, all three variants: 1365 checks (exhaustive)

Byte count
  every byte count 0...300,000, unit selection: 300001 checks (exhaustive)
  every 1024 boundary, plus or minus 2, never prints 1024.0: 20 checks (exhaustive)
  negatives mirror positives: 8 checks (exhaustive)

2978260 checks, 0 failures
all exhaustive checks passed
```

## Benchmarks

```
200,000 iterations per row after a 5,000 iteration warm-up, inputs varied per iteration.
Each block is repeated 3 times, because ordering and thermal effects move these numbers.

64 bytes to hex: does the cross-module generic specialize?
  round 1:
  map { String(format:) }.joined()   39737 ns/call
  cross-module generic (as shipped)  2788 ns/call   14.3x vs map { String(format:) }.joined()
  same body, @inlinable              201 ns/call   197.3x vs map { String(format:) }.joined()
  before hoisting the tables         4394 ns/call   9.0x vs map { String(format:) }.joined()
  round 2:
  map { String(format:) }.joined()   38215 ns/call
  cross-module generic (as shipped)  2723 ns/call   14.0x vs map { String(format:) }.joined()
  same body, @inlinable              197 ns/call   193.6x vs map { String(format:) }.joined()
  before hoisting the tables         4365 ns/call   8.8x vs map { String(format:) }.joined()
  round 3:
  map { String(format:) }.joined()   38127 ns/call
  cross-module generic (as shipped)  2730 ns/call   14.0x vs map { String(format:) }.joined()
  same body, @inlinable              243 ns/call   157.2x vs map { String(format:) }.joined()
  before hoisting the tables         4459 ns/call   8.5x vs map { String(format:) }.joined()

Double to two fraction digits
  round 1:
  String(format:)          646 ns/call
  shipped (vsnprintf)      318 ns/call   2.0x vs String(format:)
  withUnsafeBytes variant  277 ns/call   2.3x vs String(format:)
  .lazy.map variant        374 ns/call   1.7x vs String(format:)
  round 2:
  String(format:)          627 ns/call
  shipped (vsnprintf)      329 ns/call   1.9x vs String(format:)
  withUnsafeBytes variant  279 ns/call   2.3x vs String(format:)
  .lazy.map variant        370 ns/call   1.7x vs String(format:)
  round 3:
  String(format:)          667 ns/call
  shipped (vsnprintf)      330 ns/call   2.0x vs String(format:)
  withUnsafeBytes variant  277 ns/call   2.4x vs String(format:)
  .lazy.map variant        373 ns/call   1.8x vs String(format:)

One byte to two hex digits
  round 1:
  String(format:)  506 ns/call
  shipped          31 ns/call   16.6x vs String(format:)
  round 2:
  String(format:)  534 ns/call
  shipped          31 ns/call   17.4x vs String(format:)
  round 3:
  String(format:)  529 ns/call
  shipped          33 ns/call   16.1x vs String(format:)

String(format:) fixed overhead
  round 1:
  String(format: "%d", 7)            510 ns/call
  NSString(format:), no bridge back  423 ns/call
  raw vsnprintf, reused buffer       325 ns/call
  round 2:
  String(format: "%d", 7)            521 ns/call
  NSString(format:), no bridge back  427 ns/call
  raw vsnprintf, reused buffer       324 ns/call
  round 3:
  String(format: "%d", 7)            518 ns/call
  NSString(format:), no bridge back  412 ns/call
  raw vsnprintf, reused buffer       317 ns/call

```
