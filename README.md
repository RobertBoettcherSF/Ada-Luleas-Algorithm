# Ada-Luleas-Algorithm

The **Luleå algorithm** for longest prefix matching (LPM) of IPv4 addresses, in Ada 2022.
It follows Degermark, Brodnik, Carlsson and Pink, *Small Forwarding Tables for Fast Routing
Lookups* (SIGCOMM 1997): a compressed three-level trie that keeps a whole routing table in a few
bytes per entry.

## How it works

1. **Preprocessing** (`Preprocess_Routing_Table`). A longer prefix that overlaps a shorter one
   splits the shorter one into the pieces it does not cover (`Split_Prefix`). The prefix tree is then
   completed with dummy entries (`Info = No_Route`) for address ranges without a route
   (`Complete_Tree`). The result is sorted, disjoint and covers all 2^32 addresses.
2. **Level 1** (prefix lengths 0 to 16). One bit per 16-bit segment of the address (65,536 bits); a
   bit is set where a leaf of the completed tree starts (a *head*). Only the heads are stored, one
   datum each: routing information, "no route", or a pointer to a level-2 chunk.
   The bit vector is compressed into 4,096 **code words** (10-bit maptable row, 6-bit offset) plus a
   **base index** per 64 bits. The datum index of a segment is
   `base index + code word offset + maptable value - 1`.
3. **Maptable.** Leaves of a complete binary tree can only produce 677 different 16-bit masks, plus
   the all-zero mask: 678 rows of 16 prefix counts, built when the package is elaborated.
4. **Levels 2 and 3** (lengths 17 to 24 and 25 to 32). Chunks of 256 entries for 8 more bits:
   *sparse* (up to 8 heads, positions listed), *dense* (9 to 63 heads, 16 code words) or *very dense*
   (more, with base indexes). The paper allows 64 heads for a dense chunk; a 6-bit offset reaches 63,
   so the boundary here is 63.
5. **Lookup.** At most three steps, each a few array reads; `Lookup_Failure_Error` when the datum
   says "no route".

## Use

```ada
with Lulea_Algorithm; use Lulea_Algorithm;

Table : constant Routing_Table :=
  [(Route_Prefix => (String_To_IPv4 ("10.0.0.0"), 8),
    Info         => (Next_Hop => String_To_IPv4 ("192.168.0.1"), If_Index => 1, Metric => 10)),
   (Route_Prefix => (String_To_IPv4 ("10.1.0.0"), 16),
    Info         => (Next_Hop => String_To_IPv4 ("192.168.0.2"), If_Index => 2, Metric => 5))];

Trie : constant Lulea_Trie := Original_Lulea.Build_Trie (Table);
Hop  : constant Routing_Info := Lookup (Trie, String_To_IPv4 ("10.1.2.3"));   --  interface 2
```

* `Original_Lulea.Build_Trie` preprocesses and builds; `Build_Lulea_Trie` takes a table that
  `Preprocess_Routing_Table` already returned.
* Errors: `Invalid_Prefix_Error` (address bits set below the prefix length), `Invalid_Address_Error`
  (bad dotted decimal), `Empty_Routing_Table_Error`, `Preprocessing_Error` (a prefix given twice, or a
  route carrying the reserved `No_Route` information), `Lookup_Failure_Error`.
* `Lulea_Algorithm.Dynamic_Lulea` adds `Add_Entry` and `Remove_Entry`. The trie is static, so each
  change rebuilds it from the current routes.
* `Statistics`, `Size_In_Bytes` and `Print_Lulea_Trie` describe a built trie;
  `Compute_Base_Index`, `Compute_Offset` and `Compute_Maptable_Value` expose one step each of the
  level-1 arithmetic.

## Build and test

```
make test     # tests.adb: unit tests with hand-computed expectations
make check    # check_lpm.adb: 400 random tables against a brute-force LPM, fixed seed
```

Everything builds with `gnatmake -gnat2022 -gnatwa -gnata` and no warnings. Both programs exit
with status 1 when a check fails.

* `tests.adb`: 32,348 checks: conversion, validation, overlap, bit extraction, `Split_Prefix`,
  completeness and LPM-equivalence of the preprocessed table, hand-written tables on all three levels
  and at range boundaries, the 678-row maptable, sparse/dense/very dense chunks, the arithmetic of the
  helper functions, and dynamic updates.
* `check_lpm.adb` (seed 1997_08_01): 400 random tables of up to 150 routes, clustered in a few /16s
  with bursts of consecutive /32s so that all chunk kinds occur. Every route's first and last address
  and their neighbours are probed, plus 1,500 random addresses per table, through both build paths
  (1.6 million lookups, 48 % without a route). Each answer must equal the brute-force answer, and the
  lookup must fail exactly when no prefix matches. It also replays random add/remove sequences
  against the dynamic table.
* The checks were mutation-tested: breaking one line of `Lookup`, `Split_Prefix` or the gap fill makes
  them fail.

## Limits

* A routing table change needs a rebuild (the Luleå trie is static). Preprocessing is
  O(n log n) plus vector moves; lookups are constant time.
* The incremental structures of Sundström's thesis (XTC, Hybrid Tree LPM, IPv6) are not implemented.
* Prefix lengths 0 to 32 only; IPv4 only.
* `No_Route` (`Next_Hop = 0, If_Index = -1, Metric = -1`) marks gaps and cannot be used by a route.
* `Size_In_Bytes` counts the paper's layout (16-bit entries); the in-memory Ada records are larger.

## License

See `LICENSE`.
