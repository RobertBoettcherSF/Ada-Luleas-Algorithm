--  Lulea_Algorithm.adb
--
--  Body of the Luleå algorithm package; the structure is described in the spec.

with Ada.Containers;
with Ada.Text_IO;

package body Lulea_Algorithm is

   use type Ada.Containers.Count_Type;

   package Route_Vectors is new Ada.Containers.Vectors (Positive, Route_Entry);
   package Mask_Vectors  is new Ada.Containers.Vectors (Natural, Unsigned_16);
   package Mask_Sorting  is new Mask_Vectors.Generic_Sorting;

   --  ========================================================================
   --  Prefix arithmetic
   --  ========================================================================

   --  Number of addresses covered by a prefix of length L.
   function Block_Size (L : Prefix_Length) return Unsigned_64 is
     (Unsigned_64 (2) ** (32 - Natural (L)));

   --  A with the bits below the first L bits cleared.
   function Canonical (A : IPv4_Address; L : Natural) return IPv4_Address is
   begin
      if L = 0 then
         return 0;
      elsif L = 32 then
         return A;
      end if;
      return A - A mod 2 ** (32 - L);
   end Canonical;

   --  P contains A (P is assumed to be valid).
   function Covers (P : Prefix; A : IPv4_Address) return Boolean is
     (Canonical (A, Natural (P.Length)) = P.Address);

   function Is_Valid_Prefix (Pfx : Prefix) return Boolean is
     (Canonical (Pfx.Address, Natural (Pfx.Length)) = Pfx.Address);

   function Prefixes_Overlap (P1, P2 : Prefix) return Boolean is
      Common : constant Natural := Natural'Min (Natural (P1.Length), Natural (P2.Length));
   begin
      return Canonical (P1.Address, Common) = Canonical (P2.Address, Common);
   end Prefixes_Overlap;

   function Extract_Bits (Address : IPv4_Address; Start : Integer; Length : Integer) return Integer is
   begin
      if Start < 0 or else Length < 0 or else Length > 31 or else Start + Length > 32 then
         raise Invalid_Prefix_Error with "invalid bit range" & Start'Image & Length'Image;
      end if;
      if Length = 0 then
         return 0;
      end if;
      return Integer ((Address / 2 ** (32 - Start - Length)) mod 2 ** Length);
   end Extract_Bits;

   --  ========================================================================
   --  Text conversion
   --  ========================================================================

   function Trim_Image (N : Natural) return String is
      S : constant String := Natural'Image (N);
   begin
      return S (S'First + 1 .. S'Last);
   end Trim_Image;

   function IPv4_To_String (Address : IPv4_Address) return String is
   begin
      return Trim_Image (Natural (Address / 2 ** 24)) & "."
        & Trim_Image (Natural ((Address / 2 ** 16) mod 256)) & "."
        & Trim_Image (Natural ((Address / 2 ** 8) mod 256)) & "."
        & Trim_Image (Natural (Address mod 256));
   end IPv4_To_String;

   function String_To_IPv4 (S : String) return IPv4_Address is
      Result : Unsigned_64 := 0;
      Field  : Natural := 0;
      Digits_In_Field : Natural := 0;
      Dots   : Natural := 0;
   begin
      for C of S loop
         if C in '0' .. '9' then
            Field := Field * 10 + (Character'Pos (C) - Character'Pos ('0'));
            Digits_In_Field := Digits_In_Field + 1;
            if Digits_In_Field > 3 or else Field > 255 then
               raise Invalid_Address_Error with "field out of range in '" & S & "'";
            end if;
         elsif C = '.' then
            if Digits_In_Field = 0 or else Dots = 3 then
               raise Invalid_Address_Error with "misplaced '.' in '" & S & "'";
            end if;
            Result := Result * 256 + Unsigned_64 (Field);
            Dots := Dots + 1;
            Field := 0;
            Digits_In_Field := 0;
         else
            raise Invalid_Address_Error with "unexpected character in '" & S & "'";
         end if;
      end loop;
      if Digits_In_Field = 0 or else Dots /= 3 then
         raise Invalid_Address_Error with "not four fields: '" & S & "'";
      end if;
      return IPv4_Address (Result * 256 + Unsigned_64 (Field));
   end String_To_IPv4;

   --  ========================================================================
   --  Maptable: all 16-bit masks that complete-tree leaves can produce
   --  ========================================================================
   --
   --  Bit j of a mask is set when segment j of the 16-segment block starts a
   --  leaf. A tree of height h is one leaf (bit 0 only) or two trees of height
   --  h - 1 side by side: 1, 2, 5, 26, 677 shapes for h = 0 .. 4. A block that
   --  lies inside a leaf of an earlier block has no head: the all-zero mask.

   Row_Count : constant := 678;

   type Mask_Array is array (0 .. Row_Count - 1) of Unsigned_16;
   type Row is array (0 .. 15) of Natural range 0 .. 16;
   type Row_Array is array (0 .. Row_Count - 1) of Row;

   function Shapes (Height : Natural) return Mask_Vectors.Vector is
      Result : Mask_Vectors.Vector;
   begin
      Result.Append (1);
      if Height > 0 then
         declare
            Half  : constant Mask_Vectors.Vector := Shapes (Height - 1);
            Shift : constant Natural := 2 ** (Height - 1);
         begin
            for L of Half loop
               for R of Half loop
                  Result.Append (L or Shift_Left (R, Shift));
               end loop;
            end loop;
         end;
      end if;
      return Result;
   end Shapes;

   function Make_Masks return Mask_Array is
      V      : Mask_Vectors.Vector := Shapes (4);
      Result : Mask_Array := [others => 0];
   begin
      V.Append (0);
      Mask_Sorting.Sort (V);
      if V.Length /= Row_Count then
         raise Program_Error with "maptable has" & V.Length'Image & " masks, expected 678";
      end if;
      for I in Result'Range loop
         Result (I) := V (I);
      end loop;
      return Result;
   end Make_Masks;

   function Make_Rows (Masks : Mask_Array) return Row_Array is
      Result : Row_Array := [others => [others => 0]];
   begin
      for I in Masks'Range loop
         declare
            Count : Natural := 0;
         begin
            for J in 0 .. 15 loop
               if (Masks (I) and Shift_Left (1, J)) /= 0 then
                  Count := Count + 1;
               end if;
               Result (I) (J) := Count;
            end loop;
         end;
      end loop;
      return Result;
   end Make_Rows;

   Masks : constant Mask_Array := Make_Masks;
   Rows  : constant Row_Array := Make_Rows (Masks);

   --  Row number of a mask (binary search; Masks is sorted).
   function Mask_Index (Mask : Unsigned_16) return Natural is
      Low  : Natural := Masks'First;
      High : Natural := Masks'Last;
   begin
      while Low <= High loop
         declare
            Mid : constant Natural := (Low + High) / 2;
         begin
            if Masks (Mid) = Mask then
               return Mid;
            elsif Masks (Mid) < Mask then
               Low := Mid + 1;
            else
               High := Mid - 1;
            end if;
         end;
      end loop;
      raise Preprocessing_Error with "bit mask is not the leaf pattern of a complete prefix tree";
   end Mask_Index;

   function Maptable_Row_Count return Natural is (Row_Count);

   --  ========================================================================
   --  Preprocessing
   --  ========================================================================

   function Split_Prefix (Large_Prefix : Prefix; Small_Prefix : Prefix) return Prefix_Array is
   begin
      if not Prefixes_Overlap (Large_Prefix, Small_Prefix) then
         return [1 => Large_Prefix];
      elsif Small_Prefix.Length <= Large_Prefix.Length then
         return Prefix_Array'[1 .. 0 => Large_Prefix];
      end if;
      declare
         Count  : constant Natural := Natural (Small_Prefix.Length - Large_Prefix.Length);
         Result : Prefix_Array (1 .. Count);
      begin
         --  At each length K between the two, the sibling of Small_Prefix's
         --  ancestor of length K lies inside Large_Prefix and misses Small_Prefix.
         for I in Result'Range loop
            declare
               K : constant Natural := Natural (Large_Prefix.Length) + I;
            begin
               Result (I) :=
                 (Address => Canonical (Small_Prefix.Address, K) xor IPv4_Address (2 ** (32 - K)),
                  Length  => Prefix_Length (K));
            end;
         end loop;
         return Result;
      end;
   end Split_Prefix;

   function To_Table (V : Route_Vectors.Vector) return Routing_Table is
      Result : Routing_Table (1 .. Natural (V.Length));
   begin
      for I in Result'Range loop
         Result (I) := V (I);
      end loop;
      return Result;
   end To_Table;

   --  Appends dummy entries covering [From, To): largest aligned blocks first.
   procedure Add_Gap (Result : in out Route_Vectors.Vector; From, To : Unsigned_64) is
      Cur : Unsigned_64 := From;
   begin
      while Cur < To loop
         declare
            Size : Unsigned_64 := (if Cur = 0 then 2 ** 32 else Cur and (not Cur + 1));
            Bits : Natural := 32;
         begin
            while Size > To - Cur loop
               Size := Size / 2;
            end loop;
            while Unsigned_64 (2) ** (32 - Bits) < Size loop
               Bits := Bits - 1;
            end loop;
            Result.Append
              (Route_Entry'(Route_Prefix => (Address => IPv4_Address (Cur), Length => Prefix_Length (Bits)),
                            Info         => No_Route));
            Cur := Cur + Size;
         end;
      end loop;
   end Add_Gap;

   function By_Address (L, R : Route_Entry) return Boolean is
     (L.Route_Prefix.Address < R.Route_Prefix.Address
      or else (L.Route_Prefix.Address = R.Route_Prefix.Address
               and then L.Route_Prefix.Length < R.Route_Prefix.Length));

   function By_Length (L, R : Route_Entry) return Boolean is
     (L.Route_Prefix.Length < R.Route_Prefix.Length
      or else (L.Route_Prefix.Length = R.Route_Prefix.Length
               and then L.Route_Prefix.Address < R.Route_Prefix.Address));

   package Address_Sorting is new Route_Vectors.Generic_Sorting (By_Address);
   package Length_Sorting  is new Route_Vectors.Generic_Sorting (By_Length);

   function Complete_Tree (Entries : Routing_Table) return Routing_Table is
      V      : Route_Vectors.Vector;
      Result : Route_Vectors.Vector;
      Next   : Unsigned_64 := 0;
   begin
      for E of Entries loop
         if not Is_Valid_Prefix (E.Route_Prefix) then
            raise Invalid_Prefix_Error with
              IPv4_To_String (E.Route_Prefix.Address) & "/" & Trim_Image (Natural (E.Route_Prefix.Length));
         end if;
         V.Append (E);
      end loop;
      Address_Sorting.Sort (V);
      for E of V loop
         declare
            Start : constant Unsigned_64 := Unsigned_64 (E.Route_Prefix.Address);
         begin
            if Start < Next then
               raise Preprocessing_Error with
                 "overlapping prefixes at " & IPv4_To_String (E.Route_Prefix.Address);
            end if;
            Add_Gap (Result, Next, Start);
            Result.Append (E);
            Next := Start + Block_Size (E.Route_Prefix.Length);
         end;
      end loop;
      Add_Gap (Result, Next, 2 ** 32);
      return To_Table (Result);
   end Complete_Tree;

   function Preprocess_Routing_Table (Entries : Routing_Table) return Routing_Table is
      By_Len : Route_Vectors.Vector;
      Pieces : Route_Vectors.Vector;   --  disjoint, sorted by address

      --  Index of the last piece starting at or before A; 0 when there is none.
      function Find_Piece (A : IPv4_Address) return Natural is
         Low    : Natural := 1;
         High   : Natural := Natural (Pieces.Length);
         Result : Natural := 0;
      begin
         while Low <= High loop
            declare
               Mid : constant Natural := (Low + High) / 2;
            begin
               if Pieces (Mid).Route_Prefix.Address <= A then
                  Result := Mid;
                  Low := Mid + 1;
               else
                  High := Mid - 1;
               end if;
            end;
         end loop;
         return Result;
      end Find_Piece;
   begin
      if Entries'Length = 0 then
         raise Empty_Routing_Table_Error with "empty routing table";
      end if;
      for E of Entries loop
         if not Is_Valid_Prefix (E.Route_Prefix) then
            raise Invalid_Prefix_Error with
              IPv4_To_String (E.Route_Prefix.Address) & "/" & Trim_Image (Natural (E.Route_Prefix.Length));
         end if;
         if E.Info = No_Route then
            raise Preprocessing_Error with "route carries the reserved No_Route information";
         end if;
         By_Len.Append (E);
      end loop;
      Length_Sorting.Sort (By_Len);
      for I in 2 .. Natural (By_Len.Length) loop
         if By_Len (I).Route_Prefix = By_Len (I - 1).Route_Prefix then
            raise Preprocessing_Error with
              "prefix given twice: " & IPv4_To_String (By_Len (I).Route_Prefix.Address);
         end if;
      end loop;

      --  Shortest prefixes first, so a new route is never shorter than a piece it meets:
      --  it either lies inside one piece (split that piece around it) or touches none.
      for E of By_Len loop
         declare
            I : constant Natural := Find_Piece (E.Route_Prefix.Address);
         begin
            if I > 0 and then Covers (Pieces (I).Route_Prefix, E.Route_Prefix.Address) then
               declare
                  Old   : constant Route_Entry := Pieces (I);
                  Parts : constant Prefix_Array := Split_Prefix (Old.Route_Prefix, E.Route_Prefix);
                  Fresh : Route_Vectors.Vector;
               begin
                  for P of Parts loop
                     Fresh.Append (Route_Entry'(Route_Prefix => P, Info => Old.Info));
                  end loop;
                  Fresh.Append (E);
                  Address_Sorting.Sort (Fresh);
                  Pieces.Delete (I);
                  for K in 1 .. Natural (Fresh.Length) loop
                     Pieces.Insert (I + K - 1, Fresh (K));
                  end loop;
               end;
            else
               Pieces.Insert (I + 1, E);
            end if;
         end;
      end loop;
      return Complete_Tree (To_Table (Pieces));
   end Preprocess_Routing_Table;

   --  ========================================================================
   --  Building the trie
   --  ========================================================================

   type Bit_Array is array (Natural range <>) of Boolean;
   type Word_Array is array (Natural range <>) of Code_Word;
   type Base_Array is array (Natural range <>) of Natural;

   --  Turns a bit vector (a multiple of 16 bits) into code words and base indexes.
   --  Grouped: the offset counts heads inside a group of four code words and Bases
   --  gives the heads before each group (level 1, very dense chunks). Not grouped:
   --  the offset counts all heads before the code word (dense chunks, at most 63).
   procedure Compress
     (Bits : Bit_Array; Grouped : Boolean; Words : out Word_Array; Bases : out Base_Array)
   is
      Heads_Before  : Natural := 0;
      Group_Before  : Natural := 0;
   begin
      Bases := [others => 0];
      for B in 0 .. Bits'Length / 16 - 1 loop
         declare
            Mask : Unsigned_16 := 0;
            Ones : Natural := 0;
         begin
            if B mod 4 = 0 then
               Group_Before := Heads_Before;
               if Grouped then
                  Bases (B / 4) := Heads_Before;
               end if;
            end if;
            for J in 0 .. 15 loop
               if Bits (Bits'First + B * 16 + J) then
                  Mask := Mask or Shift_Left (1, J);
                  Ones := Ones + 1;
               end if;
            end loop;
            Words (B) :=
              (Value  => Mask_Index (Mask),
               Offset => (if Grouped then Heads_Before - Group_Before else Heads_Before));
            Heads_Before := Heads_Before + Ones;
         end;
      end loop;
   end Compress;

   function Datum_Of (T : in out Lulea_Trie; Info : Routing_Info) return Datum is
   begin
      if Info = No_Route then
         return (Kind => No_Route_Datum, Index => 0);
      end if;
      --  Pieces of one route sit side by side: share their information.
      if T.Infos.Is_Empty or else T.Infos.Last_Element /= Info then
         T.Infos.Append (Info);
      end if;
      return (Kind => Direct, Index => Natural (T.Infos.Length) - 1);
   end Datum_Of;

   --  Builds the chunk for the entries inside one level-1 segment (Level 2, 8 more
   --  bits) or one level-2 key (Level 3) and returns its number in T.Chunks.
   function Make_Chunk (T : in out Lulea_Trie; Entries : Routing_Table; Level : Positive) return Natural is
      Leaf_Max : constant Prefix_Length := (if Level = 2 then 24 else 32);
      Shift    : constant Natural := (if Level = 2 then 8 else 0);

      Pos : array (1 .. 256) of Natural;
      Dat : array (1 .. 256) of Datum;
      N   : Natural := 0;
      I   : Positive := Entries'First;
      C   : Chunk;
   begin
      C.Level := Level;
      while I <= Entries'Last loop
         declare
            E   : constant Route_Entry := Entries (I);
            Key : constant Natural := Natural ((E.Route_Prefix.Address / 2 ** Shift) mod 256);
         begin
            N := N + 1;
            Pos (N) := Key;
            if E.Route_Prefix.Length <= Leaf_Max then
               Dat (N) := Datum_Of (T, E.Info);
               I := I + 1;
            else
               --  Longer prefixes below this key: all entries with the same key.
               declare
                  J : Positive := I;
               begin
                  while J <= Entries'Last
                    and then Natural ((Entries (J).Route_Prefix.Address / 2 ** Shift) mod 256) = Key
                  loop
                     J := J + 1;
                  end loop;
                  Dat (N) := (Kind => Pointer, Index => Make_Chunk (T, Entries (I .. J - 1), Level + 1));
                  I := J;
               end;
            end if;
         end;
      end loop;

      C.Heads := N;
      for K in 1 .. N loop
         C.Data.Append (Dat (K));
      end loop;
      if N <= 8 then
         C.Kind := Sparse;
         for K in 1 .. N loop
            C.Positions (K) := Unsigned_8 (Pos (K));
         end loop;
      else
         declare
            Bits  : Bit_Array (0 .. 255) := [others => False];
            Words : Word_Array (0 .. 15);
            Bases : Base_Array (0 .. 3);
         begin
            for K in 1 .. N loop
               Bits (Pos (K)) := True;
            end loop;
            C.Kind := (if N <= 63 then Dense else Very_Dense);
            Compress (Bits, Grouped => C.Kind = Very_Dense, Words => Words, Bases => Bases);
            for K in Words'Range loop
               C.Code_Words (K) := Words (K);
            end loop;
            for K in Bases'Range loop
               C.Bases (K) := Bases (K);
            end loop;
         end;
      end if;
      T.Chunks.Append (C);
      return Natural (T.Chunks.Length) - 1;
   end Make_Chunk;

   function Build_Lulea_Trie (Entries : Routing_Table) return Lulea_Trie is
      T     : Lulea_Trie;
      Bits  : Bit_Array (0 .. 65_535) := [others => False];
      Words : Word_Array (0 .. 4_095);
      Bases : Base_Array (0 .. 1_023);
      Next  : Unsigned_64 := 0;
      I     : Positive;
   begin
      if Entries'Length = 0 then
         raise Empty_Routing_Table_Error with "empty routing table";
      end if;

      --  Must be preprocessed: valid prefixes, sorted, no overlap, no gap.
      for E of Entries loop
         if not Is_Valid_Prefix (E.Route_Prefix) then
            raise Invalid_Prefix_Error with IPv4_To_String (E.Route_Prefix.Address);
         end if;
         if Unsigned_64 (E.Route_Prefix.Address) /= Next then
            raise Preprocessing_Error with
              "table is not sorted, disjoint and complete at " & IPv4_To_String (E.Route_Prefix.Address);
         end if;
         Next := Next + Block_Size (E.Route_Prefix.Length);
      end loop;
      if Next /= 2 ** 32 then
         raise Preprocessing_Error with "table does not cover the whole address space";
      end if;

      --  Level 1: one head per leaf of length <= 16, one per segment that has longer prefixes.
      I := Entries'First;
      while I <= Entries'Last loop
         declare
            E   : constant Route_Entry := Entries (I);
            Seg : constant Natural := Natural (E.Route_Prefix.Address / 65_536);
         begin
            Bits (Seg) := True;
            if E.Route_Prefix.Length <= 16 then
               T.Data.Append (Datum_Of (T, E.Info));
               I := I + 1;
            else
               declare
                  J : Positive := I;
               begin
                  while J <= Entries'Last
                    and then Natural (Entries (J).Route_Prefix.Address / 65_536) = Seg
                  loop
                     J := J + 1;
                  end loop;
                  T.Data.Append (Datum'(Kind  => Pointer,
                                        Index => Make_Chunk (T, Entries (I .. J - 1), 2)));
                  I := J;
               end;
            end if;
         end;
      end loop;

      Compress (Bits, Grouped => True, Words => Words, Bases => Bases);
      for K in Words'Range loop
         T.Code_Words (K) := Words (K);
      end loop;
      for K in Bases'Range loop
         T.Bases (K) := Bases (K);
      end loop;
      return T;
   end Build_Lulea_Trie;

   --  ========================================================================
   --  Lookup
   --  ========================================================================

   function Chunk_Datum (C : Chunk; Key : Natural) return Datum is
   begin
      case C.Kind is
         when Sparse =>
            for I in reverse 1 .. C.Heads loop
               if Natural (C.Positions (I)) <= Key then
                  return C.Data (I - 1);
               end if;
            end loop;
            raise Program_Error with "chunk without a head at position 0";
         when Dense =>
            declare
               W : constant Code_Word := C.Code_Words (Key / 16);
            begin
               return C.Data (W.Offset + Rows (W.Value) (Key mod 16) - 1);
            end;
         when Very_Dense =>
            declare
               W : constant Code_Word := C.Code_Words (Key / 16);
            begin
               return C.Data (C.Bases (Key / 64) + W.Offset + Rows (W.Value) (Key mod 16) - 1);
            end;
      end case;
   end Chunk_Datum;

   function Lookup (Trie : Lulea_Trie; Address : IPv4_Address) return Routing_Info is
      Segment : constant Segment_Index := Segment_Index (Address / 65_536);
      W       : constant Code_Word := Trie.Code_Words (Segment / 16);
      D       : Datum :=
        Trie.Data (Trie.Bases (Segment / 64) + W.Offset + Rows (W.Value) (Segment mod 16) - 1);
   begin
      if D.Kind = Pointer then
         D := Chunk_Datum (Trie.Chunks (D.Index), Natural ((Address / 256) mod 256));
         if D.Kind = Pointer then
            D := Chunk_Datum (Trie.Chunks (D.Index), Natural (Address mod 256));
         end if;
      end if;
      case D.Kind is
         when No_Route_Datum =>
            raise Lookup_Failure_Error with "no route to " & IPv4_To_String (Address);
         when Direct =>
            return Trie.Infos (D.Index);
         when Pointer =>
            raise Program_Error with "level-3 chunk points further down";
      end case;
   end Lookup;

   package body Original_Lulea is
      function Build_Trie (Entries : Routing_Table) return Lulea_Trie is
        (Build_Lulea_Trie (Preprocess_Routing_Table (Entries)));

      function Lookup (Trie : Lulea_Trie; Address : IPv4_Address) return Routing_Info is
        (Lulea_Algorithm.Lookup (Trie, Address));
   end Original_Lulea;

   --  ========================================================================
   --  Structure access
   --  ========================================================================

   function Compute_Base_Index (Trie : Lulea_Trie; Group : Group_Index) return Natural is
     (Trie.Bases (Group));

   function Compute_Offset (Trie : Lulea_Trie; Code_Word : Code_Word_Index) return Natural is
     (Trie.Code_Words (Code_Word).Offset);

   function Compute_Maptable_Value (Trie : Lulea_Trie; Segment : Segment_Index) return Natural is
     (Rows (Trie.Code_Words (Segment / 16).Value) (Segment mod 16));

   function Statistics (Trie : Lulea_Trie) return Chunk_Statistics is
      S : Chunk_Statistics :=
        (Level1_Heads => Natural (Trie.Data.Length), others => 0);
   begin
      for C of Trie.Chunks loop
         if C.Level = 2 then
            S.Level2_Chunks := S.Level2_Chunks + 1;
         else
            S.Level3_Chunks := S.Level3_Chunks + 1;
         end if;
         case C.Kind is
            when Sparse     => S.Sparse := S.Sparse + 1;
            when Dense      => S.Dense := S.Dense + 1;
            when Very_Dense => S.Very_Dense := S.Very_Dense + 1;
         end case;
      end loop;
      return S;
   end Statistics;

   function Size_In_Bytes (Trie : Lulea_Trie) return Natural is
      Total : Natural :=
        4_096 * 2 + 1_024 * 2 + Natural (Trie.Data.Length) * 2 + Natural (Trie.Infos.Length) * 12;
   begin
      for C of Trie.Chunks loop
         case C.Kind is
            when Sparse     => Total := Total + C.Heads * 3;
            when Dense      => Total := Total + 16 * 2 + C.Heads * 2;
            when Very_Dense => Total := Total + 16 * 2 + 4 * 2 + C.Heads * 2;
         end case;
      end loop;
      return Total;
   end Size_In_Bytes;

   --  ========================================================================
   --  Output
   --  ========================================================================

   procedure Print_Route_Entry (Route : Route_Entry) is
   begin
      Ada.Text_IO.Put_Line
        (IPv4_To_String (Route.Route_Prefix.Address) & "/" & Trim_Image (Natural (Route.Route_Prefix.Length))
         & " -> next hop " & IPv4_To_String (Route.Info.Next_Hop)
         & ", interface" & Route.Info.If_Index'Image
         & ", metric" & Route.Info.Metric'Image);
   end Print_Route_Entry;

   procedure Print_Lulea_Trie (Trie : Lulea_Trie) is
      S : constant Chunk_Statistics := Statistics (Trie);
   begin
      Ada.Text_IO.Put_Line ("Luleå trie:");
      Ada.Text_IO.Put_Line ("  level 1: 4096 code words, 1024 base indexes," & S.Level1_Heads'Image & " heads");
      Ada.Text_IO.Put_Line ("  maptable:" & Row_Count'Image & " rows x 16 entries");
      Ada.Text_IO.Put_Line ("  level 2 chunks:" & S.Level2_Chunks'Image & ", level 3 chunks:" & S.Level3_Chunks'Image);
      Ada.Text_IO.Put_Line ("  chunk kinds: sparse" & S.Sparse'Image & ", dense" & S.Dense'Image
                            & ", very dense" & S.Very_Dense'Image);
      Ada.Text_IO.Put_Line ("  distinct routing informations:" & Trie.Infos.Length'Image);
      Ada.Text_IO.Put_Line ("  size:" & Size_In_Bytes (Trie)'Image & " bytes");
   end Print_Lulea_Trie;

end Lulea_Algorithm;
