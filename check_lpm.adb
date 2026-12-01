--  check_lpm.adb
--
--  Randomised comparison of the Luleå trie against a brute-force longest
--  prefix match. For every random table the lookup of each probe address must
--  equal the reference answer, and must raise Lookup_Failure_Error exactly
--  when no prefix matches. Probes are random addresses plus, for every route,
--  the first and last address of its range and their neighbours (the places
--  where an off-by-one in the compressed structure would show).
--
--  Fixed seed, printed. Build and run: make check

with Ada.Command_Line;
with Ada.Exceptions;
with Ada.Text_IO;     use Ada.Text_IO;
with Interfaces;
with Lulea_Algorithm; use Lulea_Algorithm;
with Lulea_Algorithm.Dynamic_Lulea;
with Test_Support;    use Test_Support;

procedure Check_LPM is

   Master_Seed : constant Interfaces.Unsigned_64 := 1997_08_01;   --  Degermark et al., SIGCOMM 1997
   Tables      : constant := 400;
   Random_Probes : constant := 1500;

   Sparse_Seen, Dense_Seen, Very_Dense_Seen : Natural := 0;
   Lookups : Natural := 0;
   Misses  : Natural := 0;

   procedure Compare (Trie : Lulea_Trie; Table : Routing_Table; A : IPv4_Address; Label : String) is
      Found : Boolean;
      Want  : constant Routing_Info := Brute_Force_Lookup (Table, A, Found);
      Got   : Routing_Info := No_Route;
      Raised : Boolean := False;
   begin
      Lookups := Lookups + 1;
      begin
         Got := Lookup (Trie, A);
      exception
         when Lookup_Failure_Error =>
            Raised := True;
      end;
      if Found then
         Check (not Raised and then Got = Want, Label & ": " & IPv4_To_String (A) & " should match");
      else
         Misses := Misses + 1;
         Check (Raised, Label & ": " & IPv4_To_String (A) & " has no route, lookup must fail");
      end if;
   end Compare;

   procedure Probe_Table (Table : Routing_Table; Label : String) is
      Raw  : constant Lulea_Trie := Original_Lulea.Build_Trie (Table);
      Pre  : constant Lulea_Trie := Build_Lulea_Trie (Preprocess_Routing_Table (Table));
      S    : constant Chunk_Statistics := Statistics (Raw);
   begin
      Sparse_Seen := Sparse_Seen + S.Sparse;
      Dense_Seen := Dense_Seen + S.Dense;
      Very_Dense_Seen := Very_Dense_Seen + S.Very_Dense;
      Check (Statistics (Pre) = S, Label & ": both build paths give the same structure");
      for K in 1 .. Random_Probes loop
         declare
            A : constant IPv4_Address := Rand_Address;
         begin
            Compare (Raw, Table, A, Label);
            Compare (Pre, Table, A, Label);
         end;
      end loop;
      for E of Table loop
         declare
            First : constant IPv4_Address := E.Route_Prefix.Address;
            Span  : constant IPv4_Address :=
              (if E.Route_Prefix.Length = 0 then 16#FFFFFFFF#
               else 2 ** (32 - Natural (E.Route_Prefix.Length)) - 1);
            Last  : constant IPv4_Address := First + Span;
         begin
            Compare (Raw, Table, First, Label);
            Compare (Raw, Table, Last, Label);
            Compare (Raw, Table, First - 1, Label);
            Compare (Raw, Table, Last + 1, Label);
            Compare (Raw, Table, First + IPv4_Address (Rand (Natural (IPv4_Address'Min (Span, 2 ** 30)) + 1)), Label);
         end;
      end loop;
   end Probe_Table;

   --  Dynamic table: random adds and removes, compared with the reference after each change.
   procedure Probe_Dynamic is
      use Lulea_Algorithm.Dynamic_Lulea;
      Pool : constant Routing_Table := Random_Table (60);
      Live : Routing_Table (Pool'Range);
      Has  : array (Pool'Range) of Boolean := [others => False];
      D    : Dynamic_Trie := Build_Trie (Pool (1 .. 0));

      function Current return Routing_Table is
         N : Natural := 0;
      begin
         for I in Pool'Range loop
            if Has (I) then
               N := N + 1;
            end if;
         end loop;
         declare
            R : Routing_Table (1 .. N);
            K : Natural := 0;
         begin
            for I in Pool'Range loop
               if Has (I) then
                  K := K + 1;
                  R (K) := Live (I);
               end if;
            end loop;
            return R;
         end;
      end Current;
   begin
      for Step in 1 .. 150 loop
         declare
            I : constant Positive := Pool'First + Rand (Pool'Length);
         begin
            if Has (I) then
               Remove_Entry (D, Pool (I).Route_Prefix);
               Has (I) := False;
            else
               Add_Entry (D, Pool (I));
               Live (I) := Pool (I);
               Has (I) := True;
            end if;
         end;
         declare
            Table : constant Routing_Table := Current;
         begin
            Check (Route_Count (D) = Table'Length, "dynamic: route count after step" & Step'Image);
            for K in 1 .. 60 loop
               declare
                  A     : constant IPv4_Address := Rand_Address;
                  Found : Boolean;
                  Want  : constant Routing_Info := Brute_Force_Lookup (Table, A, Found);
                  Got   : Routing_Info := No_Route;
                  Hit   : Boolean := True;
               begin
                  begin
                     Got := Lookup (D, A);
                  exception
                     when Lookup_Failure_Error =>
                        Hit := False;
                  end;
                  Lookups := Lookups + 1;
                  Check (Hit = Found and then (not Found or else Got = Want),
                         "dynamic: " & IPv4_To_String (A) & " after step" & Step'Image);
               end;
            end loop;
         end;
      end loop;
   end Probe_Dynamic;

begin
   Put_Line ("Luleå algorithm: randomised LPM check, seed" & Master_Seed'Image);
   Seed (Master_Seed);
   for T in 1 .. Tables loop
      Probe_Table (Random_Table (1 + Rand (150)), "table" & T'Image);
   end loop;
   for R in 1 .. 20 loop
      Probe_Dynamic;
   end loop;
   Put_Line ("tables" & Tables'Image & ", lookups" & Lookups'Image & " (" & Misses'Image & " without a route)");
   Put_Line ("chunks seen: sparse" & Sparse_Seen'Image & ", dense" & Dense_Seen'Image
             & ", very dense" & Very_Dense_Seen'Image);
   Check (Sparse_Seen > 0 and then Dense_Seen > 0 and then Very_Dense_Seen > 0,
          "the random tables exercise all three chunk kinds");
   Check (Misses > 0, "some probes have no route");
   Put_Line ("Checks:" & Checks_Run'Image & "  failures:" & Failures'Image);
   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
exception
   when E : others =>
      Put_Line ("UNEXPECTED EXCEPTION: " & Ada.Exceptions.Exception_Information (E));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Check_LPM;
