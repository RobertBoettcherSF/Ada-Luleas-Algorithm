--  Lulea_Algorithm.ads
--
--  The Luleå algorithm of Degermark, Brodnik, Carlsson and Pink ("Small
--  Forwarding Tables for Fast Routing Lookups", SIGCOMM 1997): a compressed
--  three-level trie for longest prefix matching (LPM) of IPv4 addresses.
--
--  Structure (levels cut the address after 16, 24 and 32 bits):
--
--  * Level 1 covers prefixes of length 0 .. 16. Think of a bit vector with
--    one bit per 16-bit segment of the address (65,536 bits). The prefix tree
--    is made complete and its leaves are "pushed" to the cut; a bit is set at
--    the first segment of every leaf (a "head"). Only the heads are stored,
--    in Data, one entry each: routing information, "no route", or a pointer
--    to a level-2 chunk when longer prefixes exist below the segment.
--  * The bit vector itself is compressed into 4,096 code words, one per
--    16-bit mask. A code word holds the mask's row number in the maptable
--    (10 bits) and the number of heads before the mask inside its group of
--    four masks (6 bits). A base index per 64 bits gives the heads before
--    the group. The index of the datum for a segment is
--       base index + code word offset + maptable value - 1
--    where the maptable value is the number of set bits at or before the
--    segment's position inside its mask.
--  * Because the bits mark leaves of a complete binary tree, only 678 different
--    16-bit masks can occur (677 tree shapes plus the all-zero mask). The
--    maptable has one row per mask with the 16 prefix counts, so a code word
--    needs 10 bits for the row.
--  * Levels 2 and 3 use chunks of 256 entries for 8 more address bits each.
--    A chunk with at most 8 heads is sparse (the head positions are listed),
--    one with 9 .. 63 heads is dense (16 code words), and one with more is
--    very dense (16 code words plus a base index per 64 bits). The paper
--    allows 64 heads for a dense chunk; with a 6-bit offset the largest
--    offset is 63, so the boundary here is 63.
--
--  Preprocessing (Preprocess_Routing_Table): a longer prefix that overlaps a
--  shorter one splits the shorter one into the pieces the longer one does not
--  cover (Split_Prefix); the prefix tree is then completed with dummy entries
--  (Routing_Info = No_Route) for address ranges without a route
--  (Complete_Tree). The result is sorted, disjoint and covers all 2**32
--  addresses, which is what Build_Lulea_Trie takes.
--
--  The Luleå trie is static: a change to the routing table needs a rebuild.
--  Dynamic_Lulea (child package) wraps that rebuild behind Add_Entry and
--  Remove_Entry. Sundström's later variants (XTC, Hybrid Tree LPM, IPv6) are
--  not implemented.

with Ada.Containers.Vectors;
with Interfaces;

package Lulea_Algorithm is

   --  ========================================================================
   --  Types
   --  ========================================================================

   type IPv4_Address is mod 2 ** 32;

   --  Prefix length 0 .. 32 (so a length above 32 cannot be written).
   type Prefix_Length is range 0 .. 32;

   type Routing_Info is record
      Next_Hop : IPv4_Address;
      If_Index : Integer;
      Metric   : Integer;
   end record;

   --  Marks an address range without a route (the dummy entries of
   --  Complete_Tree). Routes handed in by callers must not carry it.
   No_Route : constant Routing_Info := (Next_Hop => 0, If_Index => -1, Metric => -1);

   type Prefix is record
      Address : IPv4_Address;
      Length  : Prefix_Length;
   end record;

   type Route_Entry is record
      Route_Prefix : Prefix;
      Info         : Routing_Info;
   end record;

   type Routing_Table is array (Positive range <>) of Route_Entry;
   type Prefix_Array is array (Positive range <>) of Prefix;

   --  Segments of an address, as used by the helper functions below.
   subtype Group_Index   is Integer range 0 .. 1_023;    --  top 10 bits: 64 segments per group
   subtype Code_Word_Index is Integer range 0 .. 4_095;  --  top 12 bits: 16 segments per code word
   subtype Segment_Index is Integer range 0 .. 65_535;   --  top 16 bits

   type Lulea_Trie is private;

   type Chunk_Statistics is record
      Level1_Heads  : Natural;   --  entries in the level-1 data array
      Level2_Chunks : Natural;
      Level3_Chunks : Natural;
      Sparse        : Natural;   --  chunks (levels 2 and 3) by kind
      Dense         : Natural;
      Very_Dense    : Natural;
   end record;

   --  ========================================================================
   --  Exceptions
   --  ========================================================================

   --  A prefix with address bits set below its length, or a bit range outside 0 .. 31.
   Invalid_Prefix_Error      : exception;
   --  Not a dotted-decimal IPv4 address.
   Invalid_Address_Error     : exception;
   --  A table without entries where one is needed.
   Empty_Routing_Table_Error : exception;
   --  No prefix matches the address.
   Lookup_Failure_Error      : exception;
   --  Duplicate prefix, reserved No_Route info, overlapping or incomplete table.
   Preprocessing_Error       : exception;

   --  ========================================================================
   --  Preprocessing
   --  ========================================================================

   --  The pieces of Large_Prefix that Small_Prefix does not cover: one sibling
   --  prefix per level between the two lengths. Large_Prefix itself when the
   --  two do not overlap; nothing when Small_Prefix covers Large_Prefix.
   function Split_Prefix (Large_Prefix : Prefix; Small_Prefix : Prefix) return Prefix_Array;

   --  Fills the gaps of a disjoint table with dummy entries (Info = No_Route),
   --  using the fewest aligned prefixes. The result is sorted by address and covers
   --  every address. Preprocessing_Error when entries overlap; Invalid_Prefix_Error
   --  for a prefix with host bits.
   function Complete_Tree (Entries : Routing_Table) return Routing_Table;

   --  Resolves overlaps by splitting (longest prefix wins), then completes the
   --  tree. Empty_Routing_Table_Error for an empty table, Invalid_Prefix_Error
   --  for a prefix with host bits, Preprocessing_Error for a repeated prefix
   --  or a route carrying No_Route.
   function Preprocess_Routing_Table (Entries : Routing_Table) return Routing_Table;

   --  ========================================================================
   --  Core
   --  ========================================================================

   --  Entries must be as returned by Preprocess_Routing_Table (sorted, disjoint,
   --  complete); Preprocessing_Error otherwise, Empty_Routing_Table_Error when empty.
   function Build_Lulea_Trie (Entries : Routing_Table) return Lulea_Trie;

   --  Longest prefix match. Lookup_Failure_Error when no prefix matches.
   function Lookup (Trie : Lulea_Trie; Address : IPv4_Address) return Routing_Info;

   --  Preprocessing and building in one step, from a table as a caller writes it.
   package Original_Lulea is
      function Build_Trie (Entries : Routing_Table) return Lulea_Trie;
      function Lookup (Trie : Lulea_Trie; Address : IPv4_Address) return Routing_Info;
   end Original_Lulea;

   --  ========================================================================
   --  Structure access (the arithmetic of a lookup, one step at a time)
   --  ========================================================================

   --  Heads before the group of 64 segments that starts at Group * 64.
   function Compute_Base_Index (Trie : Lulea_Trie; Group : Group_Index) return Natural;

   --  Heads before code word Code_Word inside its group of four code words.
   function Compute_Offset (Trie : Lulea_Trie; Code_Word : Code_Word_Index) return Natural;

   --  Number of heads at or before Segment inside its 16-segment code word
   --  (the maptable entry).
   function Compute_Maptable_Value (Trie : Lulea_Trie; Segment : Segment_Index) return Natural;

   --  Rows of the maptable: 678.
   function Maptable_Row_Count return Natural;

   function Statistics (Trie : Lulea_Trie) return Chunk_Statistics;

   --  Size of the structure in the paper's layout: 16-bit code words, base
   --  indexes, data entries and chunk head positions, plus 12 bytes per
   --  distinct routing information.
   function Size_In_Bytes (Trie : Lulea_Trie) return Natural;

   --  ========================================================================
   --  Helpers
   --  ========================================================================

   --  Length bits of Address starting Start bits from the most significant end;
   --  Start + Length <= 32, Length <= 31, else Invalid_Prefix_Error.
   function Extract_Bits (Address : IPv4_Address; Start : Integer; Length : Integer) return Integer;

   --  No address bits set below the prefix length.
   function Is_Valid_Prefix (Pfx : Prefix) return Boolean;

   --  True when some address lies in both prefixes.
   function Prefixes_Overlap (P1, P2 : Prefix) return Boolean;

   --  Dotted decimal without padding: 192.168.1.1
   function IPv4_To_String (Address : IPv4_Address) return String;

   --  Four decimal fields of 1 .. 3 digits, each at most 255; Invalid_Address_Error otherwise.
   function String_To_IPv4 (S : String) return IPv4_Address;

   procedure Print_Route_Entry (Route : Route_Entry);
   procedure Print_Lulea_Trie (Trie : Lulea_Trie);

private

   use Interfaces;

   type Datum_Kind is (No_Route_Datum, Direct, Pointer);

   --  Direct: Index is into Infos. Pointer: Index is into Chunks.
   type Datum is record
      Kind  : Datum_Kind := No_Route_Datum;
      Index : Natural    := 0;
   end record;

   package Datum_Vectors is new Ada.Containers.Vectors (Natural, Datum);
   package Info_Vectors  is new Ada.Containers.Vectors (Natural, Routing_Info);

   type Code_Word is record
      Value  : Natural range 0 .. 1_023 := 0;   --  maptable row (10 bits)
      Offset : Natural range 0 ..    63 := 0;   --  heads before this mask in its group (6 bits)
   end record;

   type Chunk_Kind is (Sparse, Dense, Very_Dense);

   type Head_Positions is array (1 .. 8) of Unsigned_8;
   type Chunk_Code_Words is array (0 .. 15) of Code_Word;
   type Chunk_Bases is array (0 .. 3) of Natural;

   type Chunk is record
      Level      : Positive range 2 .. 3 := 2;
      Kind       : Chunk_Kind := Sparse;
      Heads      : Natural := 0;
      Positions  : Head_Positions := [others => 0];          --  Sparse only
      Code_Words : Chunk_Code_Words := [others => (0, 0)];   --  Dense, Very_Dense
      Bases      : Chunk_Bases := [others => 0];             --  Very_Dense only
      Data       : Datum_Vectors.Vector;
   end record;

   package Chunk_Vectors is new Ada.Containers.Vectors (Natural, Chunk);

   type Level1_Code_Words is array (Code_Word_Index) of Code_Word;
   type Level1_Bases is array (Group_Index) of Natural;

   type Lulea_Trie is record
      Code_Words : Level1_Code_Words := [others => (0, 0)];
      Bases      : Level1_Bases := [others => 0];
      Data       : Datum_Vectors.Vector;
      Infos      : Info_Vectors.Vector;
      Chunks     : Chunk_Vectors.Vector;
   end record;

end Lulea_Algorithm;
