# Results

Verbatim output from a single session on an Apple silicon Mac, release build.
Regenerate with `swift run -c release Fidelity` and `swift run -c release Benchmarks`.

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

## Benchmarks

```
200,000 iterations per row after a 5,000 iteration warm-up, inputs varied per iteration.
Each block is repeated 3 times, because ordering and thermal effects move these numbers.

64 bytes to hex: does the cross-module generic specialize?
  round 1:
  map { String(format:) }.joined()   40049 ns/call
  cross-module generic (as shipped)  3539 ns/call   11.3x vs map { String(format:) }.joined()
  same body, @inlinable              213 ns/call   188.0x vs map { String(format:) }.joined()
  before hoisting the tables         5571 ns/call   7.2x vs map { String(format:) }.joined()
  round 2:
  map { String(format:) }.joined()   41868 ns/call
  cross-module generic (as shipped)  2751 ns/call   15.2x vs map { String(format:) }.joined()
  same body, @inlinable              189 ns/call   221.9x vs map { String(format:) }.joined()
  before hoisting the tables         4410 ns/call   9.5x vs map { String(format:) }.joined()
  round 3:
  map { String(format:) }.joined()   42728 ns/call
  cross-module generic (as shipped)  2822 ns/call   15.1x vs map { String(format:) }.joined()
  same body, @inlinable              194 ns/call   220.7x vs map { String(format:) }.joined()
  before hoisting the tables         4429 ns/call   9.6x vs map { String(format:) }.joined()

Double to two fraction digits
  round 1:
  String(format:)          645 ns/call
  shipped (vsnprintf)      346 ns/call   1.9x vs String(format:)
  withUnsafeBytes variant  279 ns/call   2.3x vs String(format:)
  .lazy.map variant        435 ns/call   1.5x vs String(format:)
  round 2:
  String(format:)          731 ns/call
  shipped (vsnprintf)      1580 ns/call   0.5x vs String(format:)
  withUnsafeBytes variant  285 ns/call   2.6x vs String(format:)
  .lazy.map variant        574 ns/call   1.3x vs String(format:)
  round 3:
  String(format:)          985 ns/call
  shipped (vsnprintf)      340 ns/call   2.9x vs String(format:)
  withUnsafeBytes variant  354 ns/call   2.8x vs String(format:)
  .lazy.map variant        397 ns/call   2.5x vs String(format:)

One byte to two hex digits
  round 1:
  String(format:)  535 ns/call
  shipped          32 ns/call   17.0x vs String(format:)
  round 2:
  String(format:)  513 ns/call
  shipped          31 ns/call   16.6x vs String(format:)
  round 3:
  String(format:)  522 ns/call
  shipped          31 ns/call   16.8x vs String(format:)

String(format:) fixed overhead
  round 1:
  String(format: "%d", 7)            513 ns/call
  NSString(format:), no bridge back  408 ns/call
  raw vsnprintf, reused buffer       275 ns/call
  round 2:
  String(format: "%d", 7)            513 ns/call
  NSString(format:), no bridge back  416 ns/call
  raw vsnprintf, reused buffer       326 ns/call
  round 3:
  String(format: "%d", 7)            1014 ns/call
  NSString(format:), no bridge back  407 ns/call
  raw vsnprintf, reused buffer       276 ns/call

```
