--  Test_Support.ads
--
--  Shared helpers for tests.adb and check_lpm.adb: a deterministic random
--  generator, a counting Check procedure, a brute-force longest-prefix-match
--  reference that does not use anything from the Lulea package but its
--  plain data types, and a generator of random routing tables.

with Interfaces;
with Lulea_Algorithm; use Lulea_Algorithm;

package Test_Support is

   --  64-bit LCG (Knuth MMIX constants), so every run with the same seed is identical.
   procedure Seed (S : Interfaces.Unsigned_64);

   --  Uniform in 0 .. N - 1
   function Rand (N : Positive) return Natural;

   function Rand_Address return IPv4_Address;

   --  Counts every check; prints and counts failures.
   procedure Check (Condition : Boolean; Message : String);
   function Checks_Run return Natural;
   function Failures return Natural;

   --  A with its host bits (below the prefix length) cleared.
   function Canonical (A : IPv4_Address; L : Natural) return IPv4_Address;

   --  True when A lies inside P.
   function Contains (P : Prefix; A : IPv4_Address) return Boolean;

   --  Reference LPM: scan every route, keep the longest one containing Address.
   function Brute_Force_Lookup
     (Table   : Routing_Table;
      Address : IPv4_Address;
      Found   : out Boolean) return Routing_Info;

   --  Random table with canonical, pairwise different prefixes. Prefix lengths
   --  cover all three trie levels, routes cluster in a few /16s, and bursts of
   --  consecutive /32 routes create dense level-3 chunks. The result has at
   --  least Size entries.
   function Random_Table (Size : Positive) return Routing_Table;

end Test_Support;
