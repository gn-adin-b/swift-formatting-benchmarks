# fe-formatting-benchmarks

Fidelity and performance harness for the formatting shims in
`CommonSwift/FoundationEssentialsExtras` (GoodNotes-5). Those shims replace
`String(format:)`, `ByteCountFormatter`, and `ISO8601DateFormatter` for code that
compiles against FoundationEssentials, which has no class-based formatters.

Everything here is runnable, so the claims are reproducible rather than asserted:

```bash
swift run -c release Fidelity     # exits non-zero on any mismatch
swift run -c release Benchmarks
```

Release builds only. A debug build measures the optimiser, not the code.

## Layout

- `Implementations/Shipped.swift` — the implementations as shipped, plus the two
  buffer-to-String variants raised in review.
- `Implementations/Replaced.swift` — what they replaced, and the Foundation
  spellings they stand in for. Baselines, not shipping code, so it imports
  Foundation freely.
- `Implementations/Inlinable.swift` — `Shipped.seqHex` again, `@inlinable`. The
  only difference is cross-module specialization; see the finding below.
- `Fidelity` — parity checks. 54,141 checks, currently 0 failures.
- `Benchmarks` — timings, three rounds per block, since ordering and thermal
  effects move these numbers by more than the differences being measured in some
  rows.

## Fidelity findings

**Integer scaling was wrong, not just differently rounded.** The original decimal
conversion scaled by a power of ten and rounded, which disagrees with
`String(format:)` on **16,186 of 200,005** sampled values (8.1%). Scaling lifts the
Double's own representation error into the digits being rounded: 2.675 is really
2.674999..., so scaling produces `2.68` where the correct answer is `2.67`. It also
returned `0.00` for `-0.0`, and trapped outright for magnitudes that leave `UInt64`
once scaled, such as `1e30`. Delegating to `vsnprintf` matches `String(format:)`
byte for byte across the whole sweep.

**Hex is exhaustively verified.** All 256 byte values against `String(format:)` in
both cases and both the single-integer and whole-sequence forms. Exhaustive because
`Schema`'s `StateVector.hexString()` feeds `mergeableHash()` and so `ContentHash`,
where a single wrong nibble is a sync bug.

**Byte count had two bugs.** Rounding could reach a whole unit without carrying, so
1,048,575 bytes printed `1024.0 KB` instead of `1.0 MB`. Negative values never
entered the unit-selection loop at all, so -1,048,576 printed
`-1048576.0 bytes`.

## Performance findings

**`String(format:)` costs about 500 ns before formatting anything.** The simplest
possible call, `String(format: "%d", 7)`, measures ~500 ns/call. Dropping only the
bridge back to a Swift `String`, by keeping the `NSString`, saves ~90 ns. Raw
`vsnprintf` doing real work is ~270 ns. So beating `String(format:)` while
delegating to printf is not a paradox: the wrapper dominates, and the shims skip it.

**The shipped generics do not specialize across module boundaries.** This is the
finding that matters most, and it invalidated an earlier measurement of mine. All
four shim entry points are public generics (`BinaryInteger`,
`BinaryFloatingPoint`, `Sequence`) in `FoundationEssentialsExtras`, with no
`@inlinable`. Callers like `Schema` are in another module, so Swift cannot
specialize them and falls back to witness-table dispatch:

| 64 bytes to a hex string | ns/call |
| --- | --- |
| `map { String(format:) }.joined()` | ~37,700 |
| pre-hoist tables, cross-module | ~4,330 |
| **as shipped, cross-module** | **~2,800** |
| same body, `@inlinable` | ~200 |

Measuring the shim in one file with its caller reports ~200 ns, because there it
specializes. That is not the shipped configuration. Marking these `@inlinable`
(with `@usableFromInline` on the digit tables) recovers roughly 14x on the path
that feeds `ContentHash`.

It also rescales the table-hoisting win: single-file it looks like 1755 to 192 ns,
but in the shipped cross-module configuration it is ~4,330 to ~2,800, so about
1.6x rather than 9x.

**`.lazy` is a pessimization here.** Replacing the eager
`buffer.prefix(n).map { UInt8(bitPattern: $0) }` with `.lazy.map` to avoid the
intermediate array makes it slower, ~375 ns versus ~318, because
`String(decoding:)` fast-paths on contiguous storage that a `LazyMapCollection`
cannot provide. `buffer.withUnsafeBytes { String(decoding: $0.prefix(n), as: UTF8.self) }`
is the variant that helps, ~273 ns, since `CChar` and `UInt8` share layout and no
conversion is needed at all.

## Caveats

Apple silicon, single machine, no isolation from other load. Ratios within a block
are meaningful; absolute numbers are not portable. Rows differing by less than
about 15% are inside the run-to-run spread, which is why every block runs three
times.
