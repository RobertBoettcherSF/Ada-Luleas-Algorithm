with Ada.Text_IO;

package body Test_Support is
   use Interfaces;

   State       : Unsigned_64 := 1;
   Check_Count : Natural := 0;
   Fail_Count  : Natural := 0;

   procedure Seed (S : Unsigned_64) is
   begin
      State := S;
   end Seed;

   function Rand (N : Positive) return Natural is
   begin
      State := State * 6364136223846793005 + 1442695040888963407;
      return Natural ((State / 2 ** 33) mod Unsigned_64 (N));
   end Rand;

   function Rand_Address return IPv4_Address is
      Hi : constant IPv4_Address := IPv4_Address (Rand (65536));
      Lo : constant IPv4_Address := IPv4_Address (Rand (65536));
   begin
      return Hi * 65536 + Lo;
   end Rand_Address;

   procedure Check (Condition : Boolean; Message : String) is
   begin
      Check_Count := Check_Count + 1;
      if not Condition then
         Fail_Count := Fail_Count + 1;
         Ada.Text_IO.Put_Line ("  FAIL: " & Message);
      end if;
   end Check;

   function Checks_Run return Natural is (Check_Count);
   function Failures return Natural is (Fail_Count);

   function Canonical (A : IPv4_Address; L : Natural) return IPv4_Address is
   begin
      if L = 0 then
         return 0;
      elsif L = 32 then
         return A;
      end if;
      return A - A mod 2 ** (32 - L);
   end Canonical;

   function Contains (P : Prefix; A : IPv4_Address) return Boolean is
      L : constant Natural := Natural (P.Length);
   begin
      if L = 0 then
         return True;
      end if;
      return A / 2 ** (32 - L) = P.Address / 2 ** (32 - L);
   end Contains;

   function Brute_Force_Lookup
     (Table   : Routing_Table;
      Address : IPv4_Address;
      Found   : out Boolean) return Routing_Info
   is
      Best     : Integer := -1;
      Best_Idx : Positive := Table'First;
   begin
      for I in Table'Range loop
         if Contains (Table (I).Route_Prefix, Address)
           and then Integer (Table (I).Route_Prefix.Length) > Best
         then
            Best := Integer (Table (I).Route_Prefix.Length);
            Best_Idx := I;
         end if;
      end loop;
      Found := Best >= 0;
      if Found then
         return Table (Best_Idx).Info;
      end if;
      return No_Route;
   end Brute_Force_Lookup;

   function Random_Table (Size : Positive) return Routing_Table is
      Capacity : constant Positive := Size + 200;
      Result   : Routing_Table (1 .. Capacity);
      Count    : Natural := 0;
      Hot      : array (1 .. 6) of IPv4_Address;

      procedure Add (A : IPv4_Address; L : Natural) is
         P : constant Prefix := (Address => Canonical (A, L), Length => Prefix_Length (L));
      begin
         for I in 1 .. Count loop
            if Result (I).Route_Prefix = P then
               return;
            end if;
         end loop;
         if Count < Capacity then
            Count := Count + 1;
            Result (Count) :=
              (Route_Prefix => P,
               Info         => (Next_Hop => Rand_Address,
                                If_Index => Rand (64),
                                Metric   => 1 + Rand (99)));
         end if;
      end Add;

      function Hot_Address return IPv4_Address is
      begin
         if Rand (4) = 0 then
            return Rand_Address;
         end if;
         return Hot (1 + Rand (Hot'Length)) + IPv4_Address (Rand (65536));
      end Hot_Address;
   begin
      for I in Hot'Range loop
         Hot (I) := IPv4_Address (Rand (65536)) * 65536;
      end loop;

      while Count < Size loop
         if Rand (100) < 6 then
            declare
               Base : constant IPv4_Address :=
                 Canonical (Hot_Address, 24) + IPv4_Address (Rand (100));
               N    : constant Natural := 8 + Rand (120);
            begin
               for K in 0 .. N - 1 loop
                  Add (Base + IPv4_Address (K), 32);
               end loop;
            end;
         else
            declare
               Cls : constant Natural := Rand (10);
               Len : constant Natural :=
                 (if Cls < 2 then Rand (17)
                  elsif Cls < 6 then 17 + Rand (8)
                  else 25 + Rand (8));
            begin
               Add (Hot_Address, Len);
            end;
         end if;
      end loop;
      return Result (1 .. Count);
   end Random_Table;

end Test_Support;
