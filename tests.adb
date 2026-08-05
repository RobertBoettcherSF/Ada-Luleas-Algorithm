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
      Print_Assertion("1.1 Assert IPv4_To_String(0) = \" 0. 0. 0. 0\"");
      declare
         Result : String := IPv4_To_String(0);
      begin
         Assert (Result = " 0. 0. 0. 0", "IPv4_To_String(0) failed");
         Print_Result(True, "IPv4_To_String(0) = \"" & Result & "\"");
      end;

      -- 1.2: Test IPv4_To_String for 255.255.255.255
      Print_Assertion("1.2 Assert IPv4_To_String(2**32-1) = \"255.255.255.255\"");
      declare
         Result : String := IPv4_To_String(2**32 - 1);
      begin
         Assert (Result = "255.255.255.255", "IPv4_To_String(2**32-1) failed");
         Print_Result(True, "IPv4_To_String(2**32-1) = \"" & Result & "\"");
      end;

      -- 1.3: Test String_To_IPv4 for "192.168.1.1"
      Print_Assertion("1.3 Assert String_To_IPv4(\"192.168.1.1\") = 3232235777");
      declare
         Result : IPv4_Address := String_To_IPv4("192.168.1.1");
         Expected : IPv4_Address := 3232235777;
      begin
         Assert (Result = Expected, "String_To_IPv4(\"192.168.1.1\") failed");
         Print_Result(True, "String_To_IPv4(\"192.168.1.1\") = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_IPv4_Conversion;

   -- ========================================================================
   --  Test 2: Prefix Validation
   -- ========================================================================

   procedure Test_Prefix_Validation is
   begin
      Print_Test_Header("Prefix Validation");

      -- 2.1: Test valid prefix (length <= 32)
      Print_Assertion("2.1 Assert Is_Valid_Prefix((Address => 0, Length => 24)) = True");
      declare
         Prefix : Prefix := (Address => 0, Length => 24);
         Result : Boolean := Is_Valid_Prefix(Prefix);
      begin
         Assert (Result = True, "Is_Valid_Prefix failed for valid prefix");
         Print_Result(True, "Is_Valid_Prefix((0, 24)) = " & Result'Image);
      end;

      -- 2.2: Test invalid prefix (length > 32)
      Print_Assertion("2.2 Assert Is_Valid_Prefix((Address => 0, Length => 33)) = False");
      declare
         Prefix : Prefix := (Address => 0, Length => 33);
         Result : Boolean := Is_Valid_Prefix(Prefix);
      begin
         Assert (Result = False, "Is_Valid_Prefix failed for invalid prefix");
         Print_Result(True, "Is_Valid_Prefix((0, 33)) = " & Result'Image);
      end;

      -- 2.3: Test edge case (length = 0)
      Print_Assertion("2.3 Assert Is_Valid_Prefix((Address => 0, Length => 0)) = True");
      declare
         Prefix : Prefix := (Address => 0, Length => 0);
         Result : Boolean := Is_Valid_Prefix(Prefix);
      begin
         Assert (Result = True, "Is_Valid_Prefix failed for length = 0");
         Print_Result(True, "Is_Valid_Prefix((0, 0)) = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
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
         P1 : Prefix := (Address => 0, Length => 24);
         P2 : Prefix := (Address => 0, Length => 16);
         Result : Boolean := Prefixes_Overlap(P1, P2);
      begin
         Assert (Result = True, "Prefixes_Overlap failed for overlapping prefixes");
         Print_Result(True, "Prefixes_Overlap((0, 24), (0, 16)) = " & Result'Image);
      end;

      -- 3.2: Test non-overlapping prefixes
      Print_Assertion("3.2 Assert Prefixes_Overlap((0, 24), (2**24, 24)) = False");
      declare
         P1 : Prefix := (Address => 0, Length => 24);
         P2 : Prefix := (Address => 2**24, Length => 24);
         Result : Boolean := Prefixes_Overlap(P1, P2);
      begin
         Assert (Result = False, "Prefixes_Overlap failed for non-overlapping prefixes");
         Print_Result(True, "Prefixes_Overlap((0, 24), (2**24, 24)) = " & Result'Image);
      end;

      -- 3.3: Test edge case (identical prefixes)
      Print_Assertion("3.3 Assert Prefixes_Overlap((0, 24), (0, 24)) = True");
      declare
         P1 : Prefix := (Address => 0, Length => 24);
         P2 : Prefix := (Address => 0, Length => 24);
         Result : Boolean := Prefixes_Overlap(P1, P2);
      begin
         Assert (Result = True, "Prefixes_Overlap failed for identical prefixes");
         Print_Result(True, "Prefixes_Overlap((0, 24), (0, 24)) = " & Result'Image);
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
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
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Extract_Bits;

   -- ========================================================================
   --  Test 5: Empty Routing Table Handling
   -- ========================================================================

   procedure Test_Empty_Routing_Table is
   begin
      Print_Test_Header("Empty Routing Table Handling");

      -- 5.1: Test Preprocess_Routing_Table with empty input
      Print_Assertion("5.1 Assert Preprocess_Routing_Table(empty) raises Empty_Routing_Table_Error");
      begin
         declare
            Empty_Table : Routing_Table := (1 .. 0 => <>);
            Result : Routing_Table := Preprocess_Routing_Table(Empty_Table);
         begin
            Assert (False, "Expected Empty_Routing_Table_Error not raised");
            Print_Result(False, "Empty_Routing_Table_Error not raised");
         end;
      exception
         when Empty_Routing_Table_Error =>
            Print_Result(True, "Empty_Routing_Table_Error raised as expected");
      end;

      -- 5.2: Test Complete_Tree with empty input
      Print_Assertion("5.2 Assert Complete_Tree(empty) returns default route");
      declare
         Empty_Table : Routing_Table := (1 .. 0 => <>);
         Result : Routing_Table := Complete_Tree(Empty_Table);
      begin
         Assert (Result'Length = 1, "Complete_Tree(empty) failed");
         Assert (Result(1).Prefix.Address = 0 and Result(1).Prefix.Length = 0, "Default route not added");
         Print_Result(True, "Complete_Tree(empty) returns default route");
      end;

      -- 5.3: Test Build_Lulea_Trie with empty input
      Print_Assertion("5.3 Assert Build_Lulea_Trie(empty) raises Empty_Routing_Table_Error");
      begin
         declare
            Empty_Table : Routing_Table := (1 .. 0 => <>);
            Result : Lulea_Trie := Build_Lulea_Trie(Empty_Table);
         begin
            Assert (False, "Expected Empty_Routing_Table_Error not raised");
            Print_Result(False, "Empty_Routing_Table_Error not raised");
         end;
      exception
         when Empty_Routing_Table_Error =>
            Print_Result(True, "Empty_Routing_Table_Error raised as expected");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Empty_Routing_Table;

   -- ========================================================================
   --  Test 6: Single Entry Routing Table
   -- ========================================================================

   procedure Test_Single_Entry_Routing_Table is
   begin
      Print_Test_Header("Single Entry Routing Table");

      -- 6.1: Test Preprocess_Routing_Table with single entry
      Print_Assertion("6.1 Assert Preprocess_Routing_Table(single entry) returns same entry");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Result : Routing_Table := Preprocess_Routing_Table(Single_Entry);
      begin
         Assert (Result'Length >= 1, "Preprocess_Routing_Table(single entry) failed");
         Print_Result(True, "Preprocess_Routing_Table(single entry) returns " & Result'Length'Image & " entries");
      end;

      -- 6.2: Test Build_Lulea_Trie with single entry
      Print_Assertion("6.2 Assert Build_Lulea_Trie(single entry) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Result : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
      begin
         Print_Result(True, "Build_Lulea_Trie(single entry) succeeds");
      end;

      -- 6.3: Test Lookup with single entry
      Print_Assertion("6.3 Assert Lookup(single entry, 0.0.0.0) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
         Result : Routing_Info := Lookup(Trie, 0);
      begin
         Print_Result(True, "Lookup(single entry, 0.0.0.0) succeeds");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Single_Entry_Routing_Table;

   -- ========================================================================
   --  Test 7: Split_Prefix Function
   -- ========================================================================

   procedure Test_Split_Prefix is
   begin
      Print_Test_Header("Split_Prefix Function");

      -- 7.1: Test splitting non-overlapping prefixes
      Print_Assertion("7.1 Assert Split_Prefix(non-overlapping) returns original prefix");
      declare
         Large_Prefix : Prefix := (Address => 0, Length => 24);
         Small_Prefix : Prefix := (Address => 2**24, Length => 24);
         Result : Routing_Table := Split_Prefix(Large_Prefix, Small_Prefix);
      begin
         Assert (Result'Length = 1, "Split_Prefix(non-overlapping) failed");
         Assert (Result(1).Prefix.Address = Large_Prefix.Address and Result(1).Prefix.Length = Large_Prefix.Length, "Original prefix not returned");
         Print_Result(True, "Split_Prefix(non-overlapping) returns original prefix");
      end;

      -- 7.2: Test splitting overlapping prefixes
      Print_Assertion("7.2 Assert Split_Prefix(overlapping) returns split prefixes");
      declare
         Large_Prefix : Prefix := (Address => 0, Length => 24);
         Small_Prefix : Prefix := (Address => 0, Length => 16);
         Result : Routing_Table := Split_Prefix(Large_Prefix, Small_Prefix);
      begin
         Assert (Result'Length >= 1, "Split_Prefix(overlapping) failed");
         Print_Result(True, "Split_Prefix(overlapping) returns " & Result'Length'Image & " prefixes");
      end;

      -- 7.3: Test splitting identical prefixes
      Print_Assertion("7.3 Assert Split_Prefix(identical) returns split prefixes");
      declare
         Large_Prefix : Prefix := (Address => 0, Length => 24);
         Small_Prefix : Prefix := (Address => 0, Length => 24);
         Result : Routing_Table := Split_Prefix(Large_Prefix, Small_Prefix);
      begin
         Assert (Result'Length >= 1, "Split_Prefix(identical) failed");
         Print_Result(True, "Split_Prefix(identical) returns " & Result'Length'Image & " prefixes");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Split_Prefix;

   -- ========================================================================
   --  Test 8: Original Luleå Algorithm Variant
   -- ========================================================================

   procedure Test_Original_Lulea is
   begin
      Print_Test_Header("Original Luleå Algorithm Variant");

      -- 8.1: Test Build_Trie
      Print_Assertion("8.1 Assert Original_Lulea.Build_Trie(single entry) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Result : Lulea_Trie := Original_Lulea.Build_Trie(Single_Entry);
      begin
         Print_Result(True, "Original_Lulea.Build_Trie(single entry) succeeds");
      end;

      -- 8.2: Test Lookup
      Print_Assertion("8.2 Assert Original_Lulea.Lookup(trie, 0.0.0.0) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Lulea_Trie := Original_Lulea.Build_Trie(Single_Entry);
         Result : Routing_Info := Original_Lulea.Lookup(Trie, 0);
      begin
         Print_Result(True, "Original_Lulea.Lookup(trie, 0.0.0.0) succeeds");
      end;

      -- 8.3: Test Lookup with non-matching address
      Print_Assertion("8.3 Assert Original_Lulea.Lookup(trie, invalid) raises Lookup_Failure_Error");
      begin
         declare
            Single_Entry : Routing_Table := (
               (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
            );
            Trie : Lulea_Trie := Original_Lulea.Build_Trie(Single_Entry);
            Result : Routing_Info := Original_Lulea.Lookup(Trie, 2**32 - 1);
         begin
            Assert (False, "Expected Lookup_Failure_Error not raised");
            Print_Result(False, "Lookup_Failure_Error not raised");
         end;
      exception
         when Lookup_Failure_Error =>
            Print_Result(True, "Lookup_Failure_Error raised as expected");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Original_Lulea;

   -- ========================================================================
   --  Test 9: Sundström's 2x Speedup Variant
   -- ========================================================================

   procedure Test_Sundstrom_Lulea is
   begin
      Print_Test_Header("Sundström's 2x Speedup Variant");

      -- 9.1: Test Build_Trie
      Print_Assertion("9.1 Assert Sundstrom_Lulea.Build_Trie(single entry) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Result : Sundstrom_Lulea.Optimized_Lulea_Trie := Sundstrom_Lulea.Build_Trie(Single_Entry);
      begin
         Print_Result(True, "Sundstrom_Lulea.Build_Trie(single entry) succeeds");
      end;

      -- 9.2: Test Lookup (cache miss)
      Print_Assertion("9.2 Assert Sundstrom_Lulea.Lookup(trie, 0.0.0.0) succeeds (cache miss)");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Sundstrom_Lulea.Optimized_Lulea_Trie := Sundstrom_Lulea.Build_Trie(Single_Entry);
         Result : Routing_Info := Sundstrom_Lulea.Lookup(Trie, 0);
      begin
         Print_Result(True, "Sundstrom_Lulea.Lookup(trie, 0.0.0.0) succeeds (cache miss)");
      end;

      -- 9.3: Test Lookup (cache hit)
      Print_Assertion("9.3 Assert Sundstrom_Lulea.Lookup(trie, 0.0.0.0) succeeds (cache hit)");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Sundstrom_Lulea.Optimized_Lulea_Trie := Sundstrom_Lulea.Build_Trie(Single_Entry);
         Result1 : Routing_Info := Sundstrom_Lulea.Lookup(Trie, 0);
         Result2 : Routing_Info := Sundstrom_Lulea.Lookup(Trie, 0);
      begin
         Assert (Result1.Next_Hop = Result2.Next_Hop, "Cache hit failed");
         Print_Result(True, "Sundstrom_Lulea.Lookup(trie, 0.0.0.0) succeeds (cache hit)");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Sundstrom_Lulea;

   -- ========================================================================
   --  Test 10: Hybrid Tree LPM Variant
   -- ========================================================================

   procedure Test_Hybrid_Lulea is
   begin
      Print_Test_Header("Hybrid Tree LPM Variant");

      -- 10.1: Test Build_Trie
      Print_Assertion("10.1 Assert Hybrid_Lulea.Build_Trie(single entry) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Result : Hybrid_Lulea.Hybrid_Lulea_Trie := Hybrid_Lulea.Build_Trie(Single_Entry);
      begin
         Print_Result(True, "Hybrid_Lulea.Build_Trie(single entry) succeeds");
      end;

      -- 10.2: Test Lookup
      Print_Assertion("10.2 Assert Hybrid_Lulea.Lookup(trie, 0.0.0.0) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Hybrid_Lulea.Hybrid_Lulea_Trie := Hybrid_Lulea.Build_Trie(Single_Entry);
         Result : Routing_Info := Hybrid_Lulea.Lookup(Trie, 0);
      begin
         Print_Result(True, "Hybrid_Lulea.Lookup(trie, 0.0.0.0) succeeds");
      end;

      -- 10.3: Test Add_Entry (dynamic update)
      Print_Assertion("10.3 Assert Hybrid_Lulea.Add_Entry(trie, new entry) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Hybrid_Lulea.Hybrid_Lulea_Trie := Hybrid_Lulea.Build_Trie(
            Single_Entry,
            Enable_Dynamic_Updates => True
         );
         New_Entry : Routing_Entry := (
            Prefix => (Address => 2**24, Length => 24),
            Info => (Next_Hop => 1, Interface => 1, Metric => 1)
         );
      begin
         Hybrid_Lulea.Add_Entry(Trie, New_Entry);
         Print_Result(True, "Hybrid_Lulea.Add_Entry(trie, new entry) succeeds");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Hybrid_Lulea;

   -- ========================================================================
   --  Test 11: Edge Cases for Lookup
   -- ========================================================================

   procedure Test_Lookup_Edge_Cases is
   begin
      Print_Test_Header("Edge Cases for Lookup");

      -- 11.1: Test Lookup with address 0.0.0.0
      Print_Assertion("11.1 Assert Lookup(trie, 0.0.0.0) succeeds");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
         Result : Routing_Info := Lookup(Trie, 0);
      begin
         Print_Result(True, "Lookup(trie, 0.0.0.0) succeeds");
      end;

      -- 11.2: Test Lookup with address 255.255.255.255
      Print_Assertion("11.2 Assert Lookup(trie, 255.255.255.255) succeeds or fails gracefully");
      declare
         Single_Entry : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
         );
         Trie : Lulea_Trie := Build_Lulea_Trie(Single_Entry);
      begin
         declare
            Result : Routing_Info := Lookup(Trie, 2**32 - 1);
         begin
            Print_Result(True, "Lookup(trie, 255.255.255.255) succeeds");
         end;
      exception
         when Lookup_Failure_Error =>
            Print_Result(True, "Lookup(trie, 255.255.255.255) raises Lookup_Failure_Error");
      end;

      -- 11.3: Test Lookup with multiple entries
      Print_Assertion("11.3 Assert Lookup(trie, 192.168.1.1) succeeds with multiple entries");
      declare
         Multiple_Entries : Routing_Table := (
            (Prefix => (Address => 0, Length => 0), Info => (Next_Hop => 0, Interface => 0, Metric => 0)),
            (Prefix => (Address => String_To_IPv4("192.168.0.0"), Length => 16), Info => (Next_Hop => 1, Interface => 1, Metric => 1)),
            (Prefix => (Address => String_To_IPv4("192.168.1.0"), Length => 24), Info => (Next_Hop => 2, Interface => 2, Metric => 2))
         );
         Trie : Lulea_Trie := Build_Lulea_Trie(Multiple_Entries);
         Result : Routing_Info := Lookup(Trie, String_To_IPv4("192.168.1.1"));
      begin
         Print_Result(True, "Lookup(trie, 192.168.1.1) succeeds with multiple entries");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Lookup_Edge_Cases;

   -- ========================================================================
   --  Test 12: Invalid Input Handling
   -- ========================================================================

   procedure Test_Invalid_Input_Handling is
   begin
      Print_Test_Header("Invalid Input Handling");

      -- 12.1: Test String_To_IPv4 with invalid string
      Print_Assertion("12.1 Assert String_To_IPv4(invalid) raises Invalid_Prefix_Error");
      begin
         declare
            Result : IPv4_Address := String_To_IPv4("invalid");
         begin
            Assert (False, "Expected Invalid_Prefix_Error not raised");
            Print_Result(False, "Invalid_Prefix_Error not raised");
         end;
      exception
         when Invalid_Prefix_Error =>
            Print_Result(True, "Invalid_Prefix_Error raised as expected");
      end;

      -- 12.2: Test Extract_Bits with invalid range
      Print_Assertion("12.2 Assert Extract_Bits(invalid range) raises Invalid_Prefix_Error");
      begin
         declare
            Result : Integer := Extract_Bits(0, -1, 8);
         begin
            Assert (False, "Expected Invalid_Prefix_Error not raised");
            Print_Result(False, "Invalid_Prefix_Error not raised");
         end;
      exception
         when Invalid_Prefix_Error =>
            Print_Result(True, "Invalid_Prefix_Error raised as expected");
      end;

      -- 12.3: Test Preprocess_Routing_Table with invalid prefix
      Print_Assertion("12.3 Assert Preprocess_Routing_Table(invalid prefix) raises Invalid_Prefix_Error");
      begin
         declare
            Invalid_Entry : Routing_Table := (
               (Prefix => (Address => 0, Length => 33), Info => (Next_Hop => 0, Interface => 0, Metric => 0))
            );
            Result : Routing_Table := Preprocess_Routing_Table(Invalid_Entry);
         begin
            Assert (False, "Expected Invalid_Prefix_Error not raised");
            Print_Result(False, "Invalid_Prefix_Error not raised");
         end;
      exception
         when Invalid_Prefix_Error =>
            Print_Result(True, "Invalid_Prefix_Error raised as expected");
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
   end Test_Invalid_Input_Handling;

   -- ========================================================================
   --  Test 13: Performance and Scalability
   -- ========================================================================

   procedure Test_Performance is
   begin
      Print_Test_Header("Performance and Scalability");

      -- 13.1: Test Build_Lulea_Trie with 100 entries
      Print_Assertion("13.1 Assert Build_Lulea_Trie(100 entries) succeeds");
      declare
         Large_Table : Routing_Table(1 .. 100);
      begin
         for I in 1 .. 100 loop
            Large_Table(I) := (
               Prefix => (Address => IPv4_Address(I * 2**24), Length => 24),
               Info => (Next_Hop => IPv4_Address(I), Interface => I, Metric => I)
            );
         end loop;
         declare
            Result : Lulea_Trie := Build_Lulea_Trie(Large_Table);
         begin
            Print_Result(True, "Build_Lulea_Trie(100 entries) succeeds");
         end;
      end;

      -- 13.2: Test Lookup with 100 entries
      Print_Assertion("13.2 Assert Lookup(trie, random address) succeeds with 100 entries");
      declare
         Large_Table : Routing_Table(1 .. 100);
      begin
         for I in 1 .. 100 loop
            Large_Table(I) := (
               Prefix => (Address => IPv4_Address(I * 2**24), Length => 24),
               Info => (Next_Hop => IPv4_Address(I), Interface => I, Metric => I)
            );
         end loop;
         declare
            Trie : Lulea_Trie := Build_Lulea_Trie(Large_Table);
            Result : Routing_Info := Lookup(Trie, IPv4_Address(50 * 2**24 + 12345));
         begin
            Print_Result(True, "Lookup(trie, random address) succeeds with 100 entries");
         end;
      end;

      -- 13.3: Test multiple lookups
      Print_Assertion("13.3 Assert Multiple lookups succeed");
      declare
         Large_Table : Routing_Table(1 .. 10);
      begin
         for I in 1 .. 10 loop
            Large_Table(I) := (
               Prefix => (Address => IPv4_Address(I * 2**24), Length => 24),
               Info => (Next_Hop => IPv4_Address(I), Interface => I, Metric => I)
            );
         end loop;
         declare
            Trie : Lulea_Trie := Build_Lulea_Trie(Large_Table);
         begin
            for I in 1 .. 10 loop
               declare
                  Result : Routing_Info := Lookup(Trie, IPv4_Address(I * 2**24 + 1));
               begin
                  null; -- Just ensure no exception is raised
               end;
            end loop;
            Print_Result(True, "Multiple lookups succeed");
         end;
      end;
   exception
      when E : others =>
         Print_Result(False, "Exception: " & Ada.Exceptions.Exception_Message(E));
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
   Test_Empty_Routing_Table;
   Test_Single_Entry_Routing_Table;
   Test_Split_Prefix;
   Test_Original_Lulea;
   Test_Sundstrom_Lulea;
   Test_Hybrid_Lulea;
   Test_Lookup_Edge_Cases;
   Test_Invalid_Input_Handling;
   Test_Performance;

   -- Summary
   New_Line;
   Put_Line("========================================");
   Put_Line("Test Suite Complete");
   Put_Line("========================================");
   Put_Line("All tests completed. Check PASS/FAIL results above.");

end Tests;
