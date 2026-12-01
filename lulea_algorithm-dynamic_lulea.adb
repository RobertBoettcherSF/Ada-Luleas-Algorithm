package body Lulea_Algorithm.Dynamic_Lulea is

   --  Trie for the current routes (a single dummy 0/0 when there are none).
   function Rebuilt (Routes : Route_Vectors.Vector) return Lulea_Trie is
   begin
      if Routes.Is_Empty then
         return Build_Lulea_Trie (Complete_Tree (Routing_Table'(1 .. 0 => (Route_Prefix => (0, 0), Info => No_Route))));
      end if;
      declare
         Table : Routing_Table (1 .. Natural (Routes.Length));
      begin
         for I in Table'Range loop
            Table (I) := Routes (I);
         end loop;
         return Build_Lulea_Trie (Preprocess_Routing_Table (Table));
      end;
   end Rebuilt;

   function Build_Trie (Entries : Routing_Table) return Dynamic_Trie is
      Result : Dynamic_Trie;
   begin
      for E of Entries loop
         Result.Routes.Append (E);
      end loop;
      Result.Trie := Rebuilt (Result.Routes);
      return Result;
   end Build_Trie;

   function Route_Count (Trie : Dynamic_Trie) return Natural is (Natural (Trie.Routes.Length));

   function Lookup (Trie : Dynamic_Trie; Address : IPv4_Address) return Routing_Info is
     (Lulea_Algorithm.Lookup (Trie.Trie, Address));

   procedure Add_Entry (Trie : in out Dynamic_Trie; Route : Route_Entry) is
      Routes : Route_Vectors.Vector := Trie.Routes;
      Found  : Boolean := False;
   begin
      for I in 1 .. Natural (Routes.Length) loop
         if Routes (I).Route_Prefix = Route.Route_Prefix then
            Routes.Replace_Element (I, Route);
            Found := True;
         end if;
      end loop;
      if not Found then
         Routes.Append (Route);
      end if;
      --  Rebuild first: when the route is invalid the old table stays.
      Trie.Trie := Rebuilt (Routes);
      Trie.Routes := Routes;
   end Add_Entry;

   procedure Remove_Entry (Trie : in out Dynamic_Trie; Pfx : Prefix) is
      Routes : Route_Vectors.Vector := Trie.Routes;
   begin
      for I in 1 .. Natural (Routes.Length) loop
         if Routes (I).Route_Prefix = Pfx then
            Routes.Delete (I);
            Trie.Trie := Rebuilt (Routes);
            Trie.Routes := Routes;
            return;
         end if;
      end loop;
      raise Preprocessing_Error with "no route for " & IPv4_To_String (Pfx.Address);
   end Remove_Entry;

end Lulea_Algorithm.Dynamic_Lulea;
