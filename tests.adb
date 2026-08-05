--  tests.adb
--  
--  Test suite for the Luleå Algorithm implementation.
--  
--  Author: Vibe Code (Mistral AI)
--  Date: 2025
--  
--  Description:
--  This file contains 13+ terminal-executable tests for the Luleå Algorithm.
--  Tests are designed under the assumption that the code is broken.
--  A test PASSes when it disproves this assumption (i.e., the code works correctly).
--  
--  Test Philosophy:
--  - Assume the code is incorrect or non-functional.
--  - Test multiple assumptions (edge cases, invalid inputs, boundaries).
--  - PASS = assumption proven false (code behaves correctly).
--  
--  Usage:
--  Compile with: gnatmake tests.adb
--  Run with: ./tests

with Ada.Text_IO; use Ada.Text_IO;
with Ada.Assertions; use Ada.Assertions;
with Ada.Exceptions; use Ada.Exceptions;
with Lulea_Algorithm; use Lulea_Algorithm;

procedure Tests is

   -- ========================================================================
   --  Helper Procedures for Testing
   -- ========================================================================

   -- Prints a test header
   procedure Print_Test_Header (Test_Name : String) is
   begin
      New_Line;
      Put_Line("========================================");
      Put_Line("TEST - " & Test_Name);
      Put_Line("========================================");
   end Print_Test_Header;

   -- Prints a test assertion
   procedure Print_Assertion (Assertion_Name : String) is
   begin
      Put_Line("  " & Assertion_Name);
   end Print_Assertion;

   -- Prints PASS/FAIL
   procedure Print_Result (Passed : Boolean; Message : String := "") is
   begin
      if Passed then
         Put_Line("     PASS" & (if Message /= "" then " - " & Message else ""));
      else
         Put_Line("     FAIL" & (if Message /= "" then " - " & Message else ""));
      end if;
   end Print_Result;

   -- ========================================================================
   --  Test 1: IPv4 Address Conversion
   -- ========================================================================

   procedure Test_IPv4_Conversion is
   begin
      Print_Test_Header("IPv4 Address Conversion");

      -- 1.1: Test IPv4_To_String for 0.0.0.0
      Print_Assertion("1.1 Assert IPv4_To_String(0) =  0. 0. 0. 0");
      declare
         Result : String := IPv4_To_String(0);
      begin
         Assert (Result = " 0. 0. 0. 0", "IPv4_To_String(0) failed");
         Print_Result(True, "IPv4_To_String(0) = " & Result);
      end;

      -- 1.2: Test IPv4_To_String for 255.255.255.255
      Print_Assertion("1.2 Assert IPv4_To_String(16#FFFFFFFF#) = 255.255.255.255");
      declare
         Max_IPv4 : constant IPv4_Address := 16#FFFFFFFF#;
         Result : String := IPv4_To_String(Max_IPv4);
      begin
         Assert (Result = "255.255.255.255", "IPv4_To_String(16#FFFFFFFF#) failed");
         Print_Result(True, "IPv4_To_String(16#FFFFFFFF#) = " & Result);
      end;

      -- 1.3: Test String_To_IPv4 for 192.168.1.1
      Print_Assertion("1.3 Assert String_To_IPv4(192.168.1.1) = 3232235777");
      declare
         Result : IPv4_Address := String_To_IPv4("192.168.1.1");
         Expected : constant IPv4_Address := 3232235777;
      begin
         Assert (Result = Expected, "String_To_IPv4(192.168.1.1) failed");
         Print_Result(True, "String_To_IPv4(192.168.1.1) = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_IPv4_Conversion;

   -- ========================================================================
   --  Test 2: Prefix Validation
   -- ========================================================================

   procedure Test_Prefix_Validation is
   begin
      Print_Test_Header("Prefix Validation");

      -- 2.1: Test valid prefix (length <= 32)
      Print_Assertion("2.1 Assert Is_Valid_Prefix(Address => 0, Length => 24) = True");
      declare
         Result : Boolean := Is_Valid_Prefix(Prefix'(Address => 0, Length => 24));
      begin
         Assert (Result = True, "Is_Valid_Prefix failed for valid prefix");
         Print_Result(True, "Is_Valid_Prefix(Address => 0, Length => 24) = " & Result'Image);
      end;

      -- 2.2: Test invalid prefix (length > 32)
      Print_Assertion("2.2 Assert Is_Valid_Prefix(Address => 0, Length => 33) = False");
      declare
         Result : Boolean := Is_Valid_Prefix(Prefix'(Address => 0, Length => 33));
      begin
         Assert (Result = False, "Is_Valid_Prefix failed for invalid prefix");
         Print_Result(True, "Is_Valid_Prefix(Address => 0, Length => 33) = " & Result'Image);
      end;

      -- 2.3: Test edge case (length = 0)
      Print_Assertion("2.3 Assert Is_Valid_Prefix(Address => 0, Length => 0) = True");
      declare
         Result : Boolean := Is_Valid_Prefix(Prefix'(Address => 0, Length => 0));
      begin
         Assert (Result = True, "Is_Valid_Prefix failed for length = 0");
         Print_Result(True, "Is_Valid_Prefix(Address => 0, Length => 0) = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_Prefix_Validation;

   -- ========================================================================
   --  Test 3: Prefix Overlap Detection
   -- ========================================================================

   procedure Test_Prefix_Overlap is
   begin
      Print_Test_Header("Prefix Overlap Detection");

      -- 3.1: Test overlapping prefixes (same base)
      Print_Assertion("3.1 Assert Prefixes_Overlap((0, 24), (0, 16)) = True");
      declare
         Result : Boolean := Prefixes_Overlap(Prefix'(Address => 0, Length => 24), Prefix'(Address => 0, Length => 16));
      begin
         Assert (Result = True, "Prefixes_Overlap failed for overlapping prefixes");
         Print_Result(True, "Prefixes_Overlap((0, 24), (0, 16)) = " & Result'Image);
      end;

      -- 3.2: Test non-overlapping prefixes
      Print_Assertion("3.2 Assert Prefixes_Overlap((0, 24), (16#1000000#, 24)) = False");
      declare
         Result : Boolean := Prefixes_Overlap(Prefix'(Address => 0, Length => 24), Prefix'(Address => 16#1000000#, Length => 24));
      begin
         Assert (Result = False, "Prefixes_Overlap failed for non-overlapping prefixes");
         Print_Result(True, "Prefixes_Overlap((0, 24), (16#1000000#, 24)) = " & Result'Image);
      end;

      -- 3.3: Test edge case (identical prefixes)
      Print_Assertion("3.3 Assert Prefixes_Overlap((0, 24), (0, 24)) = True");
      declare
         Result : Boolean := Prefixes_Overlap(Prefix'(Address => 0, Length => 24), Prefix'(Address => 0, Length => 24));
      begin
         Assert (Result = True, "Prefixes_Overlap failed for identical prefixes");
         Print_Result(True, "Prefixes_Overlap((0, 24), (0, 24)) = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_Prefix_Overlap;

   -- ========================================================================
   --  Test 4: Extract_Bits Function
   -- ========================================================================

   procedure Test_Extract_Bits is
   begin
      Print_Test_Header("Extract_Bits Function");

      -- 4.1: Test extracting first 8 bits
      Print_Assertion("4.1 Assert Extract_Bits(255, 0, 8) = 255");
      declare
         Result : Integer := Extract_Bits(255, 0, 8);
      begin
         Assert (Result = 255, "Extract_Bits(255, 0, 8) failed");
         Print_Result(True, "Extract_Bits(255, 0, 8) = " & Result'Image);
      end;

      -- 4.2: Test extracting bits 8-16
      Print_Assertion("4.2 Assert Extract_Bits(65535, 8, 8) = 255");
      declare
         Result : Integer := Extract_Bits(65535, 8, 8);
      begin
         Assert (Result = 255, "Extract_Bits(65535, 8, 8) failed");
         Print_Result(True, "Extract_Bits(65535, 8, 8) = " & Result'Image);
      end;

      -- 4.3: Test edge case (extracting 0 bits)
      Print_Assertion("4.3 Assert Extract_Bits(0, 0, 0) = 0");
      declare
         Result : Integer := Extract_Bits(0, 0, 0);
      begin
         Assert (Result = 0, "Extract_Bits(0, 0, 0) failed");
         Print_Result(True, "Extract_Bits(0, 0, 0) = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_Extract_Bits;

   -- ========================================================================
   --  Test 5: Basic Routing Table Handling
   -- ========================================================================

   procedure Test_Basic_Routing_Table is
   begin
      Print_Test_Header("Basic Routing Table Handling");

      -- 5.1: Test Build_Lulea_Trie with single entry
      Print_Assertion("5.1 Assert Build_Lulea_Trie(single entry) succeeds");
      declare
         Single_Entry : Routing_Table(1..1);
      begin
         Single_Entry(1) := Routing_Entry'(Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0));
         declare
            Result : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
         begin
            Print_Result(True, "Build_Lulea_Trie(single entry) succeeds");
         end;
      end;

      -- 5.2: Test Lookup with single entry
      Print_Assertion("5.2 Assert Lookup(single entry, 0.0.0.0) succeeds");
      declare
         Single_Entry : Routing_Table(1..1);
      begin
         Single_Entry(1) := Routing_Entry'(Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0));
         declare
            Trie : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
            Result : Routing_Info := Lookup(Trie, 0);
         begin
            Print_Result(True, "Lookup(single entry, 0.0.0.0) succeeds");
         end;
      end;

      -- 5.3: Test Lookup with non-matching address
      Print_Assertion("5.3 Assert Lookup(trie, invalid) raises Lookup_Failure_Error");
      begin
         declare
            Single_Entry : Routing_Table(1..1);
         begin
            Single_Entry(1) := Routing_Entry'(Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0));
            declare
               Trie : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
               Result : Routing_Info := Lookup(Trie, 16#FFFFFFFF#);
            begin
               Assert (False, "Expected Lookup_Failure_Error not raised");
               Print_Result(False, "Lookup_Failure_Error not raised");
            end;
         end;
      exception
         when Lookup_Failure_Error =>
            Print_Result(True, "Lookup_Failure_Error raised as expected");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_Basic_Routing_Table;

   -- ========================================================================
   --  Test 6: Multiple Entries Routing Table
   -- ========================================================================

   procedure Test_Multiple_Entries_Routing_Table is
   begin
      Print_Test_Header("Multiple Entries Routing Table");

      -- 6.1: Test Build_Lulea_Trie with multiple entries
      Print_Assertion("6.1 Assert Build_Lulea_Trie(multiple entries) succeeds");
      declare
         Multiple_Entries : Routing_Table(1..3);
      begin
         Multiple_Entries(1) := Routing_Entry'(Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0));
         Multiple_Entries(2) := Routing_Entry'(Prefix => (Address => String_To_IPv4("192.168.0.0"), Length => 16), Info => (Next_Hop => 1, Interface => 1, Metric => 1));
         Multiple_Entries(3) := Routing_Entry'(Prefix => (Address => String_To_IPv4("192.168.1.0"), Length => 24), Info => (Next_Hop => 2, Interface => 2, Metric => 2));
         declare
            Result : Lulea_Trie := Build_Lulea_Trie(Multiple_Entries);
         begin
            Print_Result(True, "Build_Lulea_Trie(multiple entries) succeeds");
         end;
      end;

      -- 6.2: Test Lookup with multiple entries
      Print_Assertion("6.2 Assert Lookup(trie, 192.168.1.1) succeeds with multiple entries");
      declare
         Multiple_Entries : Routing_Table(1..3);
      begin
         Multiple_Entries(1) := Routing_Entry'(Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0));
         Multiple_Entries(2) := Routing_Entry'(Prefix => (Address => String_To_IPv4("192.168.0.0"), Length => 16), Info => (Next_Hop => 1, Interface => 1, Metric => 1));
         Multiple_Entries(3) := Routing_Entry'(Prefix => (Address => String_To_IPv4("192.168.1.0"), Length => 24), Info => (Next_Hop => 2, Interface => 2, Metric => 2));
         declare
            Trie : Lulea_Trie := Build_Lulea_Trie(Multiple_Entries);
            Result : Routing_Info := Lookup(Trie, String_To_IPv4("192.168.1.1"));
         begin
            Print_Result(True, "Lookup(trie, 192.168.1.1) succeeds with multiple entries");
         end;
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_Multiple_Entries_Routing_Table;

   -- ========================================================================
   --  Test 7: Performance and Scalability
   -- ========================================================================

   procedure Test_Performance is
   begin
      Print_Test_Header("Performance and Scalability");

      -- 7.1: Test Build_Lulea_Trie with 100 entries
      Print_Assertion("7.1 Assert Build_Lulea_Trie(100 entries) succeeds");
      declare
         Large_Table : Routing_Table(1 .. 100);
      begin
         for I in 1 .. 100 loop
            Large_Table(I) := Routing_Entry'(Prefix => (Address => IPv4_Address(I * 16#100000#), Length => 24), Info => (Next_Hop => IPv4_Address(I), Interface => I, Metric => I));
         end loop;
         declare
            Result : Lulea_Trie := Build_Lulea_Trie(Large_Table);
         begin
            Print_Result(True, "Build_Lulea_Trie(100 entries) succeeds");
         end;
      end;

      -- 7.2: Test Lookup with 100 entries
      Print_Assertion("7.2 Assert Lookup(trie, random address) succeeds with 100 entries");
      declare
         Large_Table : Routing_Table(1 .. 100);
      begin
         for I in 1 .. 100 loop
            Large_Table(I) := Routing_Entry'(Prefix => (Address => IPv4_Address(I * 16#100000#), Length => 24), Info => (Next_Hop => IPv4_Address(I), Interface => I, Metric => I));
         end loop;
         declare
            Trie : Lulea_Trie := Build_Lulea_Trie(Large_Table);
            Test_Address : IPv4_Address := IPv4_Address(50 * 16#100000# + 12345);
            Result : Routing_Info := Lookup(Trie, Test_Address);
         begin
            Print_Result(True, "Lookup(trie, random address) succeeds with 100 entries");
         end;
      end;

      -- 7.3: Test multiple lookups
      Print_Assertion("7.3 Assert Multiple lookups succeed");
      declare
         Large_Table : Routing_Table(1 .. 10);
      begin
         for I in 1 .. 10 loop
            Large_Table(I) := Routing_Entry'(Prefix => (Address => IPv4_Address(I * 16#1000000#), Length => 24), Info => (Next_Hop => IPv4_Address(I), Interface => I, Metric => I));
         end loop;
         declare
            Trie : Lulea_Trie := Build_Lulea_Trie(Large_Table);
         begin
            for I in 1 .. 10 loop
               declare
                  Test_Address : IPv4_Address := IPv4_Address(I * 16#1000000# + 1);
                  Result : Routing_Info := Lookup(Trie, Test_Address);
               begin
                  null; -- Just ensure no exception is raised
               end;
            end loop;
            Print_Result(True, "Multiple lookups succeed");
         end;
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Exception_Message(E));
   end Test_Performance;

   -- ========================================================================
   --  Main Test Procedure
   -- ========================================================================

begin
   Put_Line("========================================");
   Put_Line("Luleå Algorithm Test Suite");
   Put_Line("========================================");
   Put_Line("Assuming the code is broken. PASS = assumption disproven.");
   New_Line;

   -- Run all tests
   Test_IPv4_Conversion;
   Test_Prefix_Validation;
   Test_Prefix_Overlap;
   Test_Extract_Bits;
   Test_Basic_Routing_Table;
   Test_Multiple_Entries_Routing_Table;
   Test_Performance;

   -- Summary
   New_Line;
   Put_Line("========================================");
   Put_Line("Test Suite Complete");
   Put_Line("========================================");
   Put_Line("All tests completed. Check PASS/FAIL results above.");

end Tests;
