--  tests.adb
--
--  Unit tests for the Luleå algorithm package. Expected values come from the
--  definition of longest prefix matching and from the paper's data-structure
--  sizes, never from the code under test; the exhaustive LPM comparison is in
--  check_lpm.adb. Exit status is 1 when any check fails.
--
--  Build and run: make test

with Ada.Command_Line;
with Ada.Exceptions;    use Ada.Exceptions;
with Ada.Text_IO;       use Ada.Text_IO;
with Lulea_Algorithm;   use Lulea_Algorithm;
with Lulea_Algorithm.Dynamic_Lulea;
with Test_Support;      use Test_Support;

procedure Tests is

   function Info (N : Natural) return Routing_Info is
     (Next_Hop => IPv4_Address (N), If_Index => N, Metric => 1);

   function Entry_Of (A : String; L : Natural; N : Natural) return Route_Entry is
     (Route_Prefix => (Address => String_To_IPv4 (A), Length => Prefix_Length (L)),
      Info         => Info (N));

   procedure Header (Name : String) is
   begin
      New_Line;
      Put_Line ("TEST - " & Name);
   end Header;

   --  True when evaluating the lookup raises Lookup_Failure_Error.
   function Fails (T : Lulea_Trie; A : IPv4_Address) return Boolean is
   begin
      declare
         R : constant Routing_Info := Lookup (T, A);
      begin
         Check (R /= No_Route, "Lookup never returns the reserved No_Route info");
         return False;
      end;
   exception
      when Lookup_Failure_Error =>
         return True;
   end Fails;

   --  True when Op raises the exception with identity Id.
   function Raises (Op : not null access procedure; Id : Exception_Id) return Boolean is
   begin
      Op.all;
      return False;
   exception
      when E : others =>
         return Exception_Identity (E) = Id;
   end Raises;

   function Img (N : Natural) return String is
      S : constant String := Natural'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Img;

   ---------------------------------------------------------------------------
   procedure Test_Conversion is
      function Bad_String (I : Positive) return String is
        (case I is
            when 1 => "1.2.3",
            when 2 => "1.2.3.4.5",
            when 3 => "256.1.1.1",
            when 4 => "a.b.c.d",
            when 5 => "",
            when 6 => "1..2.3",
            when 7 => "1.2.3.-4",
            when others => "1.2.3.4 ");
   begin
      Header ("IPv4 conversion");
      Check (IPv4_To_String (0) = "0.0.0.0", "IPv4_To_String (0) = 0.0.0.0");
      Check (IPv4_To_String (16#FFFFFFFF#) = "255.255.255.255", "IPv4_To_String (max)");
      Check (IPv4_To_String (3232235777) = "192.168.1.1", "IPv4_To_String (3232235777)");
      Check (String_To_IPv4 ("192.168.1.1") = 3232235777, "String_To_IPv4 (192.168.1.1)");
      Check (String_To_IPv4 ("0.0.0.0") = 0, "String_To_IPv4 (0.0.0.0)");
      Check (String_To_IPv4 ("255.255.255.255") = 16#FFFFFFFF#, "String_To_IPv4 (max)");
      for I in 1 .. 2000 loop
         declare
            A : constant IPv4_Address := Rand_Address;
         begin
            Check (String_To_IPv4 (IPv4_To_String (A)) = A, "round trip " & IPv4_To_String (A));
         end;
      end loop;
      for I in 1 .. 8 loop
         declare
            S : constant String := Bad_String (I);

            procedure Parse is
               A : constant IPv4_Address := String_To_IPv4 (S);
            begin
               Check (IPv4_To_String (A) = "", "parsed '" & S & "' as " & IPv4_To_String (A));
            end Parse;
         begin
            Check (Raises (Parse'Access, Invalid_Address_Error'Identity),
                   "String_To_IPv4 rejects '" & S & "'");
         end;
      end loop;
   end Test_Conversion;

   ---------------------------------------------------------------------------
   procedure Test_Prefix_Validation is
   begin
      Header ("prefix validation");
      Check (Is_Valid_Prefix ((Address => 0, Length => 24)), "0.0.0.0/24 is valid");
      Check (Is_Valid_Prefix ((Address => 0, Length => 0)), "0.0.0.0/0 is valid");
      Check (Is_Valid_Prefix ((Address => String_To_IPv4 ("10.0.0.0"), Length => 8)), "10.0.0.0/8 is valid");
      Check (Is_Valid_Prefix ((Address => String_To_IPv4 ("1.2.3.4"), Length => 32)), "1.2.3.4/32 is valid");
      --  A length above 32 cannot be written (Prefix_Length is range 0 .. 32);
      --  what can be wrong is address bits below the prefix length.
      Check (not Is_Valid_Prefix ((Address => String_To_IPv4 ("192.168.1.1"), Length => 24)),
             "192.168.1.1/24 has host bits set");
      Check (not Is_Valid_Prefix ((Address => 1, Length => 0)), "0.0.0.1/0 has host bits set");
      Check (not Is_Valid_Prefix ((Address => String_To_IPv4 ("10.128.0.0"), Length => 8)),
             "10.128.0.0/8 has host bits set");
   end Test_Prefix_Validation;

   ---------------------------------------------------------------------------
   function Random_Prefix return Prefix is
      L : constant Natural := Rand (33);
   begin
      return (Canonical (Rand_Address, L), Prefix_Length (L));
   end Random_Prefix;

   procedure Test_Overlap_And_Bits is
      N : constant IPv4_Address := String_To_IPv4 ("10.0.0.0");
   begin
      Header ("overlap and bit extraction");
      Check (Prefixes_Overlap ((0, 0), (N, 8)), "default overlaps everything");
      Check (Prefixes_Overlap ((N, 8), (String_To_IPv4 ("10.1.0.0"), 16)), "nested overlap");
      Check (Prefixes_Overlap ((String_To_IPv4 ("10.1.0.0"), 16), (N, 8)), "nested overlap, other order");
      Check (not Prefixes_Overlap ((N, 8), (String_To_IPv4 ("11.0.0.0"), 8)), "siblings do not overlap");
      Check (Prefixes_Overlap ((String_To_IPv4 ("1.2.3.4"), 32), (String_To_IPv4 ("1.2.3.4"), 32)), "equal /32");
      Check (not Prefixes_Overlap ((String_To_IPv4 ("1.2.3.4"), 32), (String_To_IPv4 ("1.2.3.5"), 32)), "different /32");
      Check (Extract_Bits (16#C0A80101#, 0, 8) = 192, "first octet");
      Check (Extract_Bits (16#C0A80101#, 8, 8) = 168, "second octet");
      Check (Extract_Bits (16#C0A80101#, 0, 16) = 16#C0A8#, "first 16 bits");
      Check (Extract_Bits (16#C0A80101#, 16, 16) = 16#0101#, "last 16 bits");
      Check (Extract_Bits (16#C0A80101#, 0, 0) = 0, "zero bits");
      Check (Extract_Bits (16#FFFFFFFF#, 31, 1) = 1, "last bit");
      Check (Extract_Bits (16#FFFFFFFF#, 0, 31) = 2 ** 31 - 1, "31 bits");
      for I in 1 .. 2000 loop
         declare
            A     : constant IPv4_Address := Rand_Address;
            Start : constant Natural := Rand (32);
            Len   : constant Natural := Rand (31 - Start + 1);
            Want  : Natural := 0;
         begin
            --  Bit by bit, most significant bit first.
            for K in 0 .. Len - 1 loop
               Want := Want * 2 + Natural ((A / 2 ** (31 - (Start + K))) mod 2);
            end loop;
            Check (Extract_Bits (A, Start, Len) = Want,
                   "Extract_Bits " & IPv4_To_String (A) & Start'Image & Len'Image);
         end;
      end loop;
      declare
         procedure Too_Wide is
         begin
            Check (Extract_Bits (0, 30, 5) < 0, "Extract_Bits (0, 30, 5) returned");
         end Too_Wide;
      begin
         Check (Raises (Too_Wide'Access, Invalid_Prefix_Error'Identity),
                "Extract_Bits beyond bit 32 raises Invalid_Prefix_Error");
      end;
      for I in 1 .. 3000 loop
         declare
            P1 : constant Prefix := Random_Prefix;
            --  Half of the pairs are built to overlap: P2 is an ancestor of P1.
            L2 : constant Natural := Rand (Natural (P1.Length) + 1);
            P2 : constant Prefix :=
              (if Rand (2) = 0 then Random_Prefix
               else (Canonical (P1.Address, L2), Prefix_Length (L2)));
            --  Two prefixes overlap exactly when one contains the other's first address.
            Want : constant Boolean := Contains (P1, P2.Address) or else Contains (P2, P1.Address);
         begin
            Check (Prefixes_Overlap (P1, P2) = Want, "Prefixes_Overlap vs containment");
            Check (Prefixes_Overlap (P1 => P2, P2 => P1) = Want, "Prefixes_Overlap is symmetric");
         end;
      end loop;
   end Test_Overlap_And_Bits;

   ---------------------------------------------------------------------------
   function Piece_Count (Parts : Prefix_Array; A : IPv4_Address) return Natural is
      Covers : Natural := 0;
   begin
      for P of Parts loop
         if Contains (P, A) then
            Covers := Covers + 1;
         end if;
      end loop;
      return Covers;
   end Piece_Count;

   procedure Test_Split_Prefix is
      Large : constant Prefix := (String_To_IPv4 ("10.0.0.0"), 8);
      Small : constant Prefix := (String_To_IPv4 ("10.1.2.0"), 24);
      Parts : constant Prefix_Array := Split_Prefix (Large, Small);
   begin
      Header ("Split_Prefix");
      --  Splitting 10/8 around 10.1.2/24 leaves one sibling per level 9 .. 24.
      Check (Parts'Length = 16, "10/8 around 10.1.2/24 gives 16 pieces");
      for I in 1 .. 4000 loop
         declare
            A : constant IPv4_Address :=
              (if Rand (2) = 0 then Rand_Address else String_To_IPv4 ("10.0.0.0") + IPv4_Address (Rand (2 ** 24)));
            C : constant Natural := Piece_Count (Parts, A);
         begin
            if Contains (Small, A) then
               Check (C = 0, "no piece overlaps the small prefix " & IPv4_To_String (A));
            elsif Contains (Large, A) then
               Check (C = 1, "inside large, outside small: exactly one piece " & IPv4_To_String (A));
            else
               Check (C = 0, "outside large: no piece " & IPv4_To_String (A));
            end if;
         end;
      end loop;
      Check (Piece_Count (Parts, String_To_IPv4 ("10.1.1.255")) = 1, "10.1.1.255 is in exactly one piece");
      Check (Piece_Count (Parts, String_To_IPv4 ("10.1.3.0")) = 1, "10.1.3.0 is in exactly one piece");
      --  Disjoint prefixes: the large prefix is returned unchanged.
      declare
         R : constant Prefix_Array := Split_Prefix (Large, (String_To_IPv4 ("11.0.0.0"), 8));
      begin
         Check (R'Length = 1 and then R (R'First) = Large, "disjoint: large prefix unchanged");
      end;
      --  Small covers large (or equals it): nothing is left.
      Check (Split_Prefix (Large, (0, 0))'Length = 0, "small covers large: nothing left");
      Check (Split_Prefix (Large, Large)'Length = 0, "equal prefixes: nothing left");
   end Test_Split_Prefix;

   ---------------------------------------------------------------------------
   --  Sorted, disjoint, gapless, and the sizes add up to the whole address space.
   procedure Check_Complete_And_Disjoint (T : Routing_Table; Label : String) is
      Total   : Long_Long_Integer := 0;
      Next    : Long_Long_Integer := 0;
      Gapless : Boolean := True;
   begin
      for E of T loop
         declare
            Start : constant Long_Long_Integer := Long_Long_Integer (E.Route_Prefix.Address);
            Size  : constant Long_Long_Integer := 2 ** (32 - Natural (E.Route_Prefix.Length));
         begin
            if Start /= Next then
               Gapless := False;
            end if;
            Next := Start + Size;
            Total := Total + Size;
         end;
      end loop;
      Check (Gapless, Label & ": sorted, disjoint, no gaps");
      Check (Total = 2 ** 32, Label & ": covers the whole address space");
   end Check_Complete_And_Disjoint;

   Empty_Table : constant Routing_Table (1 .. 0) := [others => (Route_Prefix => (0, 0), Info => Info (0))];

   procedure Test_Preprocessing is
   begin
      Header ("Complete_Tree and Preprocess_Routing_Table");
      declare
         Dummy : constant Routing_Table := Complete_Tree (Empty_Table);
      begin
         Check (Dummy'Length = 1 and then Dummy (1).Info = No_Route and then Dummy (1).Route_Prefix.Length = 0,
                "empty input completes to one dummy 0/0");
      end;
      declare
         T       : constant Routing_Table :=
           Complete_Tree ([Entry_Of ("10.0.0.0", 8, 1), Entry_Of ("192.168.0.0", 16, 2)]);
         Dummies : Natural := 0;
      begin
         Check_Complete_And_Disjoint (T, "Complete_Tree two routes");
         for E of T loop
            if E.Info = No_Route then
               Dummies := Dummies + 1;
            end if;
         end loop;
         --  Gaps below 10/8, between the routes, and above 192.168/16: several dummy blocks.
         Check (Dummies >= 3, "Complete_Tree adds dummy entries for the gaps");
      end;
      declare
         procedure Overlapping is
            T : constant Routing_Table :=
              Complete_Tree ([Entry_Of ("10.0.0.0", 8, 1), Entry_Of ("10.1.0.0", 16, 2)]);
         begin
            Check (T'Length = 0, "Complete_Tree accepted overlapping prefixes");
         end Overlapping;
      begin
         Check (Raises (Overlapping'Access, Preprocessing_Error'Identity),
                "Complete_Tree rejects overlapping prefixes");
      end;

      for Round in 1 .. 60 loop
         declare
            Raw : constant Routing_Table := Random_Table (1 + Rand (80));
            Pre : constant Routing_Table := Preprocess_Routing_Table (Raw);
         begin
            Check_Complete_And_Disjoint (Pre, "Preprocess round" & Round'Image);
            for K in 1 .. 300 loop
               declare
                  A     : constant IPv4_Address := Rand_Address;
                  Found : Boolean;
                  Want  : constant Routing_Info := Brute_Force_Lookup (Raw, A, Found);
                  Got   : Routing_Info := No_Route;
               begin
                  for E of Pre loop
                     if Contains (E.Route_Prefix, A) then
                        Got := E.Info;
                     end if;
                  end loop;
                  Check (Got = Want, "preprocessed table keeps LPM for " & IPv4_To_String (A));
               end;
            end loop;
         end;
      end loop;
   end Test_Preprocessing;

   ---------------------------------------------------------------------------
   procedure Build_Empty is
      T : constant Lulea_Trie := Build_Lulea_Trie (Empty_Table);
   begin
      Check (Size_In_Bytes (T) = 0, "Build_Lulea_Trie accepted an empty table");
   end Build_Empty;

   procedure Preprocess_Empty is
      T : constant Routing_Table := Preprocess_Routing_Table (Empty_Table);
   begin
      Check (T'Length = 0, "Preprocess_Routing_Table accepted an empty table");
   end Preprocess_Empty;

   procedure Build_Host_Bits is
      T : constant Lulea_Trie := Original_Lulea.Build_Trie ([1 => Entry_Of ("192.168.1.1", 24, 1)]);
   begin
      Check (Size_In_Bytes (T) = 0, "accepted 192.168.1.1/24");
   end Build_Host_Bits;

   procedure Build_Duplicate is
      T : constant Lulea_Trie :=
        Original_Lulea.Build_Trie ([Entry_Of ("10.0.0.0", 8, 1), Entry_Of ("10.0.0.0", 8, 2)]);
   begin
      Check (Size_In_Bytes (T) = 0, "accepted the same prefix twice");
   end Build_Duplicate;

   procedure Build_Reserved is
      T : constant Lulea_Trie :=
        Original_Lulea.Build_Trie ([1 => (Route_Prefix => (0, 0), Info => No_Route)]);
   begin
      Check (Size_In_Bytes (T) = 0, "accepted a route carrying No_Route");
   end Build_Reserved;

   procedure Build_Not_Preprocessed is
      T : constant Lulea_Trie := Build_Lulea_Trie ([1 => Entry_Of ("10.0.0.0", 8, 1)]);
   begin
      Check (Size_In_Bytes (T) = 0, "accepted a table with gaps");
   end Build_Not_Preprocessed;

   procedure Test_Basic_Tables is
   begin
      Header ("basic routing tables");
      --  A default route matches every address, including 255.255.255.255.
      declare
         T : constant Lulea_Trie :=
           Build_Lulea_Trie (Preprocess_Routing_Table ([1 => Entry_Of ("0.0.0.0", 0, 7)]));
      begin
         Check (Lookup (T, 0) = Info (7), "default route matches 0.0.0.0");
         Check (Lookup (T, 16#FFFFFFFF#) = Info (7), "default route matches 255.255.255.255");
         Check (Lookup (T, String_To_IPv4 ("8.8.8.8")) = Info (7), "default route matches 8.8.8.8");
      end;
      --  Without a default route, an uncovered address is a lookup failure.
      declare
         T : constant Lulea_Trie :=
           Original_Lulea.Build_Trie ([Entry_Of ("10.0.0.0", 8, 1), Entry_Of ("192.168.1.0", 24, 2)]);
      begin
         Check (Lookup (T, String_To_IPv4 ("10.200.3.4")) = Info (1), "inside 10/8");
         Check (Lookup (T, String_To_IPv4 ("192.168.1.77")) = Info (2), "inside 192.168.1/24");
         Check (Fails (T, String_To_IPv4 ("11.0.0.0")), "11.0.0.0 has no route");
         Check (Fails (T, String_To_IPv4 ("192.168.2.0")), "192.168.2.0 has no route");
         Check (Fails (T, 0), "0.0.0.0 has no route");
         Check (Fails (T, 16#FFFFFFFF#), "255.255.255.255 has no route");
         Check (Lookup (T, String_To_IPv4 ("10.0.0.0")) = Info (1), "first address of 10/8");
         Check (Lookup (T, String_To_IPv4 ("10.255.255.255")) = Info (1), "last address of 10/8");
         Check (Fails (T, String_To_IPv4 ("9.255.255.255")), "just below 10/8");
      end;
      --  Nested prefixes across all three levels.
      declare
         T : constant Lulea_Trie := Original_Lulea.Build_Trie
           ([Entry_Of ("0.0.0.0", 0, 1), Entry_Of ("10.0.0.0", 8, 2), Entry_Of ("10.1.0.0", 16, 3),
             Entry_Of ("10.1.2.0", 24, 4), Entry_Of ("10.1.2.128", 25, 5), Entry_Of ("10.1.2.200", 32, 6)]);
      begin
         Check (Lookup (T, String_To_IPv4 ("9.9.9.9")) = Info (1), "default");
         Check (Lookup (T, String_To_IPv4 ("10.9.9.9")) = Info (2), "/8");
         Check (Lookup (T, String_To_IPv4 ("10.1.9.9")) = Info (3), "/16");
         Check (Lookup (T, String_To_IPv4 ("10.1.2.5")) = Info (4), "/24");
         Check (Lookup (T, String_To_IPv4 ("10.1.2.129")) = Info (5), "/25");
         Check (Lookup (T, String_To_IPv4 ("10.1.2.200")) = Info (6), "/32");
         Check (Lookup (T, String_To_IPv4 ("10.1.2.201")) = Info (5), "next to the /32");
         Check (Lookup (T, String_To_IPv4 ("10.1.2.127")) = Info (4), "below the /25");
      end;
      Check (Raises (Build_Empty'Access, Empty_Routing_Table_Error'Identity),
             "Build_Lulea_Trie: empty table raises Empty_Routing_Table_Error");
      Check (Raises (Preprocess_Empty'Access, Empty_Routing_Table_Error'Identity),
             "Preprocess_Routing_Table: empty table raises Empty_Routing_Table_Error");
      Check (Raises (Build_Host_Bits'Access, Invalid_Prefix_Error'Identity),
             "a prefix with host bits raises Invalid_Prefix_Error");
      Check (Raises (Build_Duplicate'Access, Preprocessing_Error'Identity),
             "the same prefix twice raises Preprocessing_Error");
      Check (Raises (Build_Reserved'Access, Preprocessing_Error'Identity),
             "a route carrying the reserved No_Route info raises Preprocessing_Error");
      Check (Raises (Build_Not_Preprocessed'Access, Preprocessing_Error'Identity),
             "Build_Lulea_Trie rejects a table that is not preprocessed");
   end Test_Basic_Tables;

   ---------------------------------------------------------------------------
   procedure Test_Structure is
      Dense_Routes : Routing_Table (1 .. 20);
      Very_Dense   : Routing_Table (1 .. 100);
   begin
      Header ("data structure: maptable, chunk kinds, helper functions");
      --  Degermark et al.: 677 complete-tree bit masks of 16 bits, plus the all-zero mask.
      Check (Maptable_Row_Count = 678, "maptable has 678 rows");

      --  Two /25s in one /24: a level-3 chunk with two heads (sparse). Its level-2 chunk has the
      --  /25 pair's pointer plus the dummy leaves that complete the tree around it:
      --  keys 0 1 2 4 8 16 32 64 128, nine heads, so it is dense.
      declare
         T : constant Lulea_Trie :=
           Original_Lulea.Build_Trie ([Entry_Of ("10.0.0.0", 25, 1), Entry_Of ("10.0.0.128", 25, 2)]);
         S : constant Chunk_Statistics := Statistics (T);
      begin
         Check (S.Level2_Chunks = 1 and then S.Level3_Chunks = 1, "one level-2 and one level-3 chunk");
         Check (S.Sparse = 1 and then S.Dense = 1 and then S.Very_Dense = 0,
                "level-3 chunk with 2 heads is sparse, level-2 chunk with 9 heads is dense");
         Check (Lookup (T, String_To_IPv4 ("10.0.0.1")) = Info (1), "sparse chunk, first half");
         Check (Lookup (T, String_To_IPv4 ("10.0.0.200")) = Info (2), "sparse chunk, second half");
         Check (Fails (T, String_To_IPv4 ("10.0.1.0")), "dense chunk: gap after the /25 pair");
         --  The positions of the heads themselves (a sparse lookup must accept an equal key).
         Check (Lookup (T, String_To_IPv4 ("10.0.0.0")) = Info (1), "sparse chunk, head at key 0");
         Check (Lookup (T, String_To_IPv4 ("10.0.0.127")) = Info (1), "sparse chunk, key before the second head");
         Check (Lookup (T, String_To_IPv4 ("10.0.0.128")) = Info (2), "sparse chunk, head at key 128");
         Check (Lookup (T, String_To_IPv4 ("10.0.0.255")) = Info (2), "sparse chunk, last key");
      end;

      for I in Dense_Routes'Range loop
         Dense_Routes (I) := Entry_Of ("172.16.5." & Img (I), 32, I);
      end loop;
      declare
         T : constant Lulea_Trie := Original_Lulea.Build_Trie (Dense_Routes);
         S : constant Chunk_Statistics := Statistics (T);
      begin
         Check (S.Dense >= 1, "20 consecutive /32s: a dense chunk");
         for I in Dense_Routes'Range loop
            Check (Lookup (T, Dense_Routes (I).Route_Prefix.Address) = Info (I), "dense chunk lookup" & I'Image);
         end loop;
         Check (Fails (T, String_To_IPv4 ("172.16.5.100")), "dense chunk: gap has no route");
      end;

      for I in Very_Dense'Range loop
         Very_Dense (I) := Entry_Of ("172.17.9." & Img (I), 32, I);
      end loop;
      declare
         T : constant Lulea_Trie := Original_Lulea.Build_Trie (Very_Dense);
         S : constant Chunk_Statistics := Statistics (T);
      begin
         Check (S.Very_Dense >= 1, "100 consecutive /32s: a very dense chunk");
         for I in Very_Dense'Range loop
            Check (Lookup (T, Very_Dense (I).Route_Prefix.Address) = Info (I), "very dense chunk lookup" & I'Image);
         end loop;
         Check (Fails (T, String_To_IPv4 ("172.17.9.150")), "very dense chunk: gap has no route");
      end;

      --  Level 1 of 0/0 plus 0.1/16 (hand-computed): the leaves of the completed tree start at
      --  segments 0, 1, 2, 4, 8, 16, 32, 64, ... (segment = top 16 bits of the address).
      declare
         T : constant Lulea_Trie :=
           Original_Lulea.Build_Trie ([Entry_Of ("0.0.0.0", 0, 1), Entry_Of ("0.1.0.0", 16, 2)]);
      begin
         Check (Compute_Base_Index (T, 0) = 0, "base index of group 0 is 0");
         Check (Compute_Base_Index (T, 1) = 7, "7 heads (segments 0 1 2 4 8 16 32) before group 1");
         Check (Compute_Offset (T, 0) = 0, "offset of code word 0 is 0");
         Check (Compute_Offset (T, 1) = 5, "5 heads before code word 1 in its group");
         Check (Compute_Offset (T, 3) = 7, "7 heads before code word 3 in its group");
         Check (Compute_Maptable_Value (T, 0) = 1, "1 head at or before segment 0");
         Check (Compute_Maptable_Value (T, 1) = 2, "2 heads at or before segment 1");
         Check (Compute_Maptable_Value (T, 2) = 3, "3 heads at or before segment 2");
         Check (Compute_Maptable_Value (T, 3) = 3, "segment 3 is not a head");
         Check (Compute_Maptable_Value (T, 4) = 4, "segment 4 is a head");
         Check (Compute_Maptable_Value (T, 15) = 5, "5 heads in code word 0");
         Check (Compute_Maptable_Value (T, 48) = 0, "code word 3 is all zero");
      end;
   end Test_Structure;

   ---------------------------------------------------------------------------
   procedure Test_Dynamic is
      use Lulea_Algorithm.Dynamic_Lulea;
      D : Dynamic_Trie := Build_Trie (Empty_Table);

      procedure Lookup_Empty is
      begin
         Check (Lookup (D, 5) = No_Route, "empty dynamic table answered a lookup");
      end Lookup_Empty;

      procedure Remove_Missing is
      begin
         Remove_Entry (D, (String_To_IPv4 ("99.0.0.0"), 8));
      end Remove_Missing;
   begin
      Header ("dynamic updates (rebuild on change)");
      Check (Route_Count (D) = 0, "starts empty");
      Check (Raises (Lookup_Empty'Access, Lookup_Failure_Error'Identity), "empty dynamic table: lookup fails");
      Add_Entry (D, Entry_Of ("10.0.0.0", 8, 1));
      Add_Entry (D, Entry_Of ("10.1.0.0", 16, 2));
      Check (Route_Count (D) = 2, "two routes");
      Check (Lookup (D, String_To_IPv4 ("10.1.5.5")) = Info (2), "after add: /16");
      Check (Lookup (D, String_To_IPv4 ("10.9.5.5")) = Info (1), "after add: /8");
      Add_Entry (D, Entry_Of ("10.1.0.0", 16, 3));
      Check (Route_Count (D) = 2, "adding an existing prefix replaces it");
      Check (Lookup (D, String_To_IPv4 ("10.1.5.5")) = Info (3), "replaced info is used");
      Remove_Entry (D, (String_To_IPv4 ("10.1.0.0"), 16));
      Check (Lookup (D, String_To_IPv4 ("10.1.5.5")) = Info (1), "after remove: falls back to /8");
      Check (Raises (Remove_Missing'Access, Preprocessing_Error'Identity),
             "removing a missing prefix raises Preprocessing_Error");
      Remove_Entry (D, (String_To_IPv4 ("10.0.0.0"), 8));
      Check (Route_Count (D) = 0, "all routes removed");
   end Test_Dynamic;

begin
   Put_Line ("Luleå algorithm: unit tests");
   Seed (20261201);
   Test_Conversion;
   Test_Prefix_Validation;
   Test_Overlap_And_Bits;
   Test_Split_Prefix;
   Test_Preprocessing;
   Test_Basic_Tables;
   Test_Structure;
   Test_Dynamic;
   New_Line;
   Put_Line ("Checks:" & Checks_Run'Image & "  failures:" & Failures'Image & "  (seed 20261201)");
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
exception
   when E : others =>
      Put_Line ("UNEXPECTED EXCEPTION: " & Exception_Information (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Tests;
