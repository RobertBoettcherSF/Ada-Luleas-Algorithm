--  Lulea_Algorithm.Dynamic_Lulea.ads
--
--  A routing table that changes. The Luleå trie is static, so every change
--  rebuilds it from the current route set: correct, and linear in the table
--  size per update. (The incremental structures of Sundström's thesis are not
--  implemented.)

package Lulea_Algorithm.Dynamic_Lulea is

   type Dynamic_Trie is private;

   --  Entries may be empty (no routes yet). Same errors as Preprocess_Routing_Table
   --  otherwise.
   function Build_Trie (Entries : Routing_Table) return Dynamic_Trie;

   function Route_Count (Trie : Dynamic_Trie) return Natural;

   --  Lookup_Failure_Error when no route matches (always so for an empty table).
   function Lookup (Trie : Dynamic_Trie; Address : IPv4_Address) return Routing_Info;

   --  Adds the route, or replaces the information of the route with the same prefix.
   --  Invalid_Prefix_Error for a prefix with host bits; Preprocessing_Error for No_Route.
   procedure Add_Entry (Trie : in out Dynamic_Trie; Route : Route_Entry);

   --  Preprocessing_Error when the prefix is not in the table.
   procedure Remove_Entry (Trie : in out Dynamic_Trie; Pfx : Prefix);

private

   package Route_Vectors is new Ada.Containers.Vectors (Positive, Route_Entry);

   type Dynamic_Trie is record
      Routes : Route_Vectors.Vector;
      Trie   : Lulea_Trie;
   end record;

end Lulea_Algorithm.Dynamic_Lulea;
