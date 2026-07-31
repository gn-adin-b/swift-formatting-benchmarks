# swift-formatting-benchmarks

Fidelity and performance harness for hand-written replacements of Swift's
`String(format:)`, `ByteCountFormatter`, and `ISO8601DateFormatter`.

Code that compiles against `FoundationEssentials` rather than full Foundation has
no class-based formatters available, so these conversions have to be written by
hand. This measures whether the replacements are correct (byte-identical to the
Foundation spelling) and what they cost.

Everything is runnable, so the claims are reproducible rather than asserted:

```bash
swift run -c release Fidelity     # 54,141 checks, seconds
swift run -c release Exhaustive   # 2,978,260 checks, every enumerable input
swift run -c release Benchmarks
```

Both check suites exit non-zero on any mismatch and print every mismatch, uncapped.

Release builds only. A debug build measures the optimiser, not the code.

[`RESULTS.md`](RESULTS.md) has the verbatim output of both, so you can see the raw
numbers without running anything. It also shows the noise: one round in that capture
has `String(format: "%d", 7)` at 1014 ns against ~513 ns in the other two, which is
why nothing here rests on a single measurement.

## Layout

- `Implementations/Shipped.swift` — the replacements, plus two buffer-to-String
  variants worth comparing.
- `Implementations/Replaced.swift` — earlier attempts, and the Foundation
  spellings they stand in for. Baselines, not shipping code, so it imports
  Foundation freely.
- `Implementations/Inlinable.swift` — `Shipped.seqHex` again, `@inlinable`. The
  only difference is cross-module specialization; see the finding below.
- `Fidelity` — the fast suite. 54,141 checks, 0 failures.
- `Exhaustive` — enumerates every input in each domain small enough to enumerate,
  and labels each group `exhaustive` or `dense sweep` so partial coverage cannot
  read as total. 2,978,260 checks, 0 failures:

  | Group | Checks | Coverage |
  | --- | --- | --- |
  | Every `UInt8` x widths 0...4 x both cases | 2,560 | exhaustive |
  | Every `UInt16` x both cases | 131,072 | exhaustive |
  | Every `Int8`, sign placement | 256 | exhaustive |
  | Every two-byte sequence | 65,536 | exhaustive |
  | Every `Float16` bit pattern x widths 0...6 | 458,752 | exhaustive |
  | Every thousandth in -200...200 x widths 0...4 | 2,000,005 | exhaustive |
  | Exponents -300...300 x mantissas x widths | 18,030 | dense sweep |
  | Edge values x widths 0...20 | 399 | exhaustive |
  | Every supported width 0...64, all three variants | 1,365 | exhaustive |
  | Every byte count 0...300,000, unit selection | 300,001 | exhaustive |
  | Every 1024 boundary +/- 2 | 20 | exhaustive |

  `Float16` is the widest float domain that is genuinely enumerable: all 65,536 bit
  patterns, including every NaN and infinity encoding. `Float` would be 4.3 billion,
  which at roughly a microsecond per check is over an hour, so wider floats are
  covered by the exponent sweep and the edge-value list instead.

  A suite that has only ever passed is indistinguishable from one whose assertions
  do nothing, so both failure paths are verified by fault injection. Swapping the
  nibble order in `Shipped.seqHex` makes `Fidelity` report 368 failures and exit 1.
  Passing `fractionDigits - 1` to `vsnprintf` makes `Exhaustive` report 1,996,616
  and exit 1.
- `Benchmarks` — timings, three rounds per block, because ordering and thermal
  effects move these numbers by more than some of the differences being measured.

## Fidelity findings

**Scaling to an integer is wrong, not just differently rounded.** A common way to
write fixed-point decimal output is to multiply by a power of ten, round, and split
the result. That disagrees with `String(format:)` on **16,186 of 200,005** sampled
values (8.1%). Multiplying lifts the Double's own representation error into the
digits being rounded: 2.675 is really 2.674999..., so scaling yields `2.68` where
the correct answer is `2.67`. It also returns `0.00` for `-0.0`, and traps outright
once `value * scale` leaves `UInt64`, which `1e30` does. Delegating to `vsnprintf`
matches `String(format:)` byte for byte across the whole sweep.

**Hex is verified exhaustively, not sampled.** Every `UInt8` and every `UInt16`
against `String(format:)` in both cases, and every two-byte sequence. Worth being
exhaustive when the output feeds a content hash, where one wrong nibble is a
correctness bug rather than a cosmetic one.

**Two padding helpers, two conventions.** Going exhaustive over signed input
surfaced that the hex helper treats `minimumWidth` as a digit count with the sign
outside it, so -5 at width 4 is `-0005`, while a separate zero-padder used for dates
counts the sign within the width, giving `-005`. Each matches its own tests, and
callers only ever pass unsigned values to the hex path, so this is latent rather
than a live bug. It is the kind of thing sampled tests miss. Note that
`String(format:)` is no oracle for signed hex at all: `printf("%04x", -128)` prints
the two's-complement `ffffff80`.

**A hand-rolled byte-count formatter had two bugs.** Rounding could reach a whole
unit without carrying, so 1,048,575 bytes printed `1024.0 KB` instead of `1.0 MB`.
Negative values never entered the unit-selection loop, so -1,048,576 printed
`-1048576.0 bytes`.

## Performance findings

**`String(format:)` costs about 500 ns before it formats anything.** The simplest
possible call, `String(format: "%d", 7)`, measures ~500 ns/call. Dropping only the
bridge back to a Swift `String`, by keeping the `NSString`, saves ~90 ns. Raw
`vsnprintf` doing real work is ~270 ns. So beating `String(format:)` while
delegating to printf is not a paradox: the wrapper dominates, and calling the C
function directly skips it.

**Public generics do not specialize across module boundaries.** This is the finding
that matters most, and it invalidated an earlier measurement. A `public` generic
method on `Sequence` in one module, called from another, cannot be specialized
without `@inlinable`, so it falls back to witness-table dispatch:

| 64 bytes to a hex string | ns/call |
| --- | --- |
| `map { String(format:) }.joined()` | ~37,700 |
| earlier version, cross-module | ~4,330 |
| **current version, cross-module** | **~2,800** |
| same body, `@inlinable` | ~200 |

Benchmarking such a helper in one file alongside its caller reports ~200 ns,
because there it specializes. That is not how a package ships. Marking it
`@inlinable` (with `@usableFromInline` on the lookup tables) recovers roughly 14x.

The same effect rescales an optimisation that looked much larger than it is:
hoisting the hex digit tables out of the function is 1755 to 192 ns measured
single-file, but ~4,330 to ~2,800 cross-module, so about 1.6x rather than 9x.

**`.lazy` is a pessimization here.** Replacing an eager
`buffer.prefix(n).map { UInt8(bitPattern: $0) }` with `.lazy.map` to avoid the
intermediate array makes it slower, ~375 ns versus ~318, because
`String(decoding:)` fast-paths on contiguous storage that a `LazyMapCollection`
cannot provide. The variant that does help is
`buffer.withUnsafeBytes { String(decoding: $0.prefix(n), as: UTF8.self) }` at
~273 ns, since `CChar` and `UInt8` share layout and no conversion is needed at all.

## Caveats

Apple silicon, single machine, no isolation from other load. Ratios within a block
are meaningful; absolute numbers are not portable. Rows differing by less than about
15% are inside the run-to-run spread, which is why every block runs three times.
