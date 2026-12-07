namespace ReproKit.Test;

using ReproKit;
using System.Environment;
using System.Reflection;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 98626 "Repro Entry Pack Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";
        TestPackTables: Codeunit "Repro Test Pack Tables";
        IsBound: Boolean;

    [Test]
    procedure PackOffTakesNoEntries()
    var
        TestHeader: Record "Repro Test Header";
        TestEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        TestEntry := Library.CreateEntry(1, 'I1', true);
        ReproKit := CreateKit('T1', TestHeader, 0, false, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestEntry), 'An entry was taken without a pack.');
    end;

    [Test]
    procedure EntriesOfUsedItemAreTakenCompletely()
    var
        TestHeader: Record "Repro Test Header";
        FirstEntry: Record "Repro Test Entry";
        SecondEntry: Record "Repro Test Entry";
        OtherEntry: Record "Repro Test Entry";
        FirstDetail: Record "Repro Test Entry Detail";
        ThirdDetail: Record "Repro Test Entry Detail";
        OtherDetail: Record "Repro Test Entry Detail";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateItem('I2', '');
        FirstEntry := Library.CreateEntry(1, 'I1', true);
        SecondEntry := Library.CreateEntry(2, 'I1', false);
        OtherEntry := Library.CreateEntry(3, 'I2', true);
        FirstDetail := Library.CreateEntryDetail(1, 1);
        Library.CreateEntryDetail(2, 1);
        ThirdDetail := Library.CreateEntryDetail(3, 2);
        OtherDetail := Library.CreateEntryDetail(4, 3);
        ReproKit := CreateKit('T1', TestHeader, 0, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.AreEqual("Repro Kit Reason"::"Entry Pack", Library.ReasonInKit(TempReproKitRecord, FirstEntry), 'Wrong reason.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, SecondEntry), 'The closed entry of the item is missing.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, FirstDetail), 'The detail of the first entry is missing.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, ThirdDetail), 'The detail of the second entry is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, OtherEntry), 'The entry of another item was taken.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, OtherDetail), 'The detail of another item was taken.');
        ReproKitTable.Get('T1', Database::"Repro Test Entry");
        Assert.AreEqual(2, ReproKitTable."No. of Records", 'Wrong number of entries in the table line.');
        Assert.AreEqual(ReproKitTable.Reason::"Entry Pack", ReproKitTable.Reason, 'Wrong reason in the table line.');
        ReproKitTable.Get('T1', Database::"Repro Test Entry Detail");
        Assert.AreEqual(3, ReproKitTable."No. of Records", 'Wrong number of details in the table line.');
    end;

    [Test]
    procedure ItemOfSmallTableGetsEntriesOnlyWhenALineUsesIt()
    var
        TestHeader: Record "Repro Test Header";
        OtherItem: Record "Repro Test Item";
        UsedEntry: Record "Repro Test Entry";
        OtherEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        // The lines and the items are small tables: both items are in the kit, only one is used.
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        OtherItem := Library.CreateItem('I2', '');
        UsedEntry := Library.CreateEntry(1, 'I1', true);
        OtherEntry := Library.CreateEntry(2, 'I2', true);
        ReproKit := CreateKit('T1', TestHeader, 100, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.AreEqual("Repro Kit Reason"::"Small Table", Library.ReasonInKit(TempReproKitRecord, OtherItem), 'The other item is not in the kit through the size rule.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, UsedEntry), 'The entry of the used item is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, OtherEntry), 'An item that is only in the kit through the size rule got entries.');
    end;

    [Test]
    procedure ItemOfSmallTableGetsEntriesWhenADetailPointsToIt()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        UsedEntry: Record "Repro Test Entry";
        OtherEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        LineNo: Integer;
    begin
        // Four lines are above the limit of three, so the line of the header is a detail. The two items are a small table.
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateItem('I2', '');
        Library.CreateHeader('H2');
        for LineNo := 1 to 3 do
            Library.CreateLine('H2', LineNo, TestLine.Type::" ", '');
        UsedEntry := Library.CreateEntry(1, 'I1', true);
        OtherEntry := Library.CreateEntry(2, 'I2', true);
        ReproKit := CreateKit('T1', TestHeader, 3, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        TestLine.Get('H1', 10000);
        Assert.AreEqual("Repro Kit Reason"::Detail, Library.ReasonInKit(TempReproKitRecord, TestLine), 'The line is not a detail.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, UsedEntry), 'The entry of the used item is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, OtherEntry), 'An item that is only in the kit through the size rule got entries.');
    end;

    [Test]
    procedure OpenFilterTakesOpenEntriesAndTheLastRecord()
    var
        TestHeader: Record "Repro Test Header";
        OpenEntry: Record "Repro Test Entry";
        ClosedEntry: Record "Repro Test Entry";
        OpenDetail: Record "Repro Test Entry Detail";
        ClosedDetail: Record "Repro Test Entry Detail";
        FirstSetup: Record "Repro Test Setup";
        LastSetup: Record "Repro Test Setup";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        OpenEntry := Library.CreateEntry(1, 'I1', true);
        ClosedEntry := Library.CreateEntry(2, 'I1', false);
        OpenDetail := Library.CreateEntryDetail(1, 1);
        ClosedDetail := Library.CreateEntryDetail(2, 2);
        FirstSetup := CreateSetup('A');
        LastSetup := CreateSetup('B');
        ReproKit := CreateKit('T1', TestHeader, 0, false, true);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, OpenEntry), 'The open entry is missing.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, OpenDetail), 'The detail of the open entry is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, ClosedEntry), 'A closed entry was taken.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, ClosedDetail), 'The detail of a closed entry was taken.');
        Assert.AreEqual("Repro Kit Reason"::"Entry Pack", Library.ReasonInKit(TempReproKitRecord, LastSetup), 'The last record is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, FirstSetup), 'More than the last record was taken.');
    end;

    [Test]
    procedure LastRecordIsNotTakenWithoutEntries()
    var
        TestHeader: Record "Repro Test Header";
        LastSetup: Record "Repro Test Setup";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateEntry(1, 'I1', false);
        LastSetup := CreateSetup('B');
        ReproKit := CreateKit('T1', TestHeader, 0, false, true);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsFalse(Library.InKit(TempReproKitRecord, LastSetup), 'The last record was taken although the pack took no entry.');
    end;

    [Test]
    procedure ItemAboveTheLimitGetsNothing()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        TestEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        EntryNo: Integer;
    begin
        Initialize(2, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateItem('I2', '');
        Library.CreateLine('H1', 20000, TestLine.Type::Item, 'I2');
        for EntryNo := 1 to 3 do
            Library.CreateEntry(EntryNo, 'I1', true);
        Library.CreateEntry(4, 'I2', true);
        Library.CreateEntry(5, 'I2', true);
        ReproKit := CreateKit('T1', TestHeader, 0, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Entry");
        Assert.AreEqual(2, TempReproKitRecord.Count(), 'Wrong number of entries.');
        TempReproKitRecord.Reset();
        TestEntry.Get(1);
        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestEntry), 'An item above the limit got a part of its entries.');
        TestEntry.Get(5);
        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestEntry), 'The item below the limit is not complete.');
        ReproKitTable.Get('T1', Database::"Repro Test Entry");
        Assert.AreEqual('Repro Test Item I1 has more than 2 records in this table and gets no entries.', ReproKitTable."Skip Reason", 'Wrong note.');
        Assert.IsFalse(ReproKitTable.Truncated, 'The line is marked as truncated.');
    end;

    [Test]
    procedure KitLimitKeepsWholeItems()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        TestEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        FirstItemNo: Code[20];
    begin
        // Room for three records: one item with two entries fits, the other one gets nothing.
        Initialize(0, 3);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateItem('I2', '');
        Library.CreateLine('H1', 20000, TestLine.Type::Item, 'I2');
        Library.CreateEntry(1, 'I1', true);
        Library.CreateEntry(2, 'I1', true);
        Library.CreateEntry(3, 'I2', true);
        Library.CreateEntry(4, 'I2', true);
        ReproKit := CreateKit('T1', TestHeader, 0, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Entry");
        Assert.AreEqual(2, TempReproKitRecord.Count(), 'Wrong number of entries.');
        TempReproKitRecord.FindSet();
        TestEntry.GetBySystemId(TempReproKitRecord."Record System Id");
        FirstItemNo := TestEntry."Item No.";
        TempReproKitRecord.Next();
        TestEntry.GetBySystemId(TempReproKitRecord."Record System Id");
        Assert.AreEqual(FirstItemNo, TestEntry."Item No.", 'The entries belong to different items.');
        ReproKitTable.Get('T1', Database::"Repro Test Entry");
        Assert.IsTrue(ReproKitTable.Truncated, 'The line is not marked as truncated.');
    end;

    [Test]
    procedure NoteCountsAllItemsAboveTheLimit()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        EntryNo: Integer;
    begin
        Initialize(1, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateItem('I2', '');
        Library.CreateLine('H1', 20000, TestLine.Type::Item, 'I2');
        for EntryNo := 1 to 2 do
            Library.CreateEntry(EntryNo, 'I1', true);
        for EntryNo := 3 to 4 do
            Library.CreateEntry(EntryNo, 'I2', true);
        ReproKit := CreateKit('T1', TestHeader, 0, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Entry");
        Assert.IsTrue(TempReproKitRecord.IsEmpty(), 'An item above the limit got entries.');
        Assert.IsTrue(ReproKitTable.Get('T1', Database::"Repro Test Entry"), 'The table line of the entries is missing.');
        Assert.IsTrue(ReproKitTable."Skip Reason".Contains('and 1 more have more than 1 records'), 'The note does not count the second item.');
    end;

    [Test]
    procedure DetailsOfManyEntriesAreReadInBlocks()
    var
        TestHeader: Record "Repro Test Header";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        EntryNo: Integer;
    begin
        // More entries than one block of the detail query holds.
        Initialize(0, 0);
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        Library.CreateItem('I2', '');
        for EntryNo := 1 to 450 do begin
            Library.CreateEntry(EntryNo, 'I1', true);
            Library.CreateEntryDetail(EntryNo, EntryNo);
        end;
        Library.CreateEntry(451, 'I2', true);
        Library.CreateEntryDetail(451, 451);
        ReproKit := CreateKit('T1', TestHeader, 0, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Entry");
        Assert.AreEqual(450, TempReproKitRecord.Count(), 'Wrong number of entries.');
        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Entry Detail");
        Assert.AreEqual(450, TempReproKitRecord.Count(), 'Wrong number of details.');
    end;

    [Test]
    procedure LinesBeyondTheStepLimitAreNoted()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        UsedEntry: Record "Repro Test Entry";
        LateEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        LineNo: Integer;
    begin
        // The lines are a small table. Only the first 1,000 lines of the header are checked, the item of line 1,001 is not seen.
        Initialize(0, 0);
        TestHeader := Library.CreateHeader('H1');
        Library.CreateItem('I1', '');
        Library.CreateItem('I2', '');
        for LineNo := 1 to 1000 do
            Library.CreateLine('H1', LineNo, TestLine.Type::Item, 'I1');
        Library.CreateLine('H1', 1001, TestLine.Type::Item, 'I2');
        UsedEntry := Library.CreateEntry(1, 'I1', true);
        LateEntry := Library.CreateEntry(2, 'I2', true);
        ReproKit := CreateKit('T1', TestHeader, 1100, true, false);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, UsedEntry), 'The entry of an item on the first lines is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, LateEntry), 'A line behind the limit was checked.');
        Assert.IsTrue(ReproKitTable.Get('T1', Database::"Repro Test Line"), 'The table line of the lines is missing.');
        Assert.IsTrue(ReproKitTable.Truncated, 'The table line does not show that lines were left out.');
        Assert.IsTrue(ReproKitTable."Skip Reason".Contains('were checked for the entry packs'), 'The table line has no note.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure EntriesArriveInTheNewCompany()
    var
        TestHeader: Record "Repro Test Header";
        TestEntry: Record "Repro Test Entry";
        TestEntryDetail: Record "Repro Test Entry Detail";
        ReproKit: Record "Repro Kit";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
    begin
        InitializeWithCompany();
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        TestEntry := Library.CreateEntry(4711, 'I1', true);
        TestEntryDetail := Library.CreateEntryDetail(4712, 4711);
        ReproKit := CreateKit('TEST-PACK', TestHeader, 0, true, false);

        ReproKitMgt.CreateCompany(ReproKit);

        VerifyEntriesInCompany('REPRO-TEST-PACK', TestEntry, TestEntryDetail);
        ReproKitMgt.DeleteCompany(ReproKit);
        Cleanup();
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure EntriesArriveThroughTheKitFile()
    var
        TestHeader: Record "Repro Test Header";
        TestEntry: Record "Repro Test Entry";
        TestEntryDetail: Record "Repro Test Entry Detail";
        ReproKit: Record "Repro Kit";
        ImportedKit: Record "Repro Kit";
        Exporter: Codeunit "Repro Kit Exporter";
        Importer: Codeunit "Repro Kit Importer";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        InitializeWithCompany();
        TestHeader := CreateHeaderWithItem('H1', 'I1');
        TestEntry := Library.CreateEntry(4711, 'I1', true);
        TestEntryDetail := Library.CreateEntryDetail(4712, 4711);
        ReproKit := CreateKit('TEST-PACK', TestHeader, 0, true, false);
        Exporter.BuildKit(ReproKit, TempBlob);

        TempBlob.CreateInStream(InStr);
        Importer.Open(InStr);
        Importer.Import(ImportedKit);
        Importer.Close();

        Assert.IsTrue(ImportedKit."Include Inventory", 'The imported kit does not show the inventory pack.');
        Assert.IsFalse(ImportedKit."Include Open Entries", 'The imported kit shows a pack that was off.');
        VerifyEntriesInCompany('REPRO-TEST-PACK', TestEntry, TestEntryDetail);
        ReproKitMgt.DeleteCompany(ImportedKit);
        Cleanup();
    end;

    [Test]
    procedure StandardPackTablesPointToExistingTablesAndFields()
    var
        TempPackTable: Record "Repro Kit Pack Table" temporary;
        TempParent: Record "Repro Kit Pack Table" temporary;
        Field: Record Field;
        EntryPacks: Codeunit "Repro Kit Entry Packs";
    begin
        // Metadata only: no record of a standard table is read or written.
        EntryPacks.GetStandardPackTables(TempPackTable);
        TempParent.Copy(TempPackTable, true);

        Assert.AreEqual(9, TempPackTable.Count(), 'Wrong number of standard pack tables.');
        TempPackTable.FindSet();
        repeat
            Assert.IsTrue(TableExists(TempPackTable."Table ID"), StrSubstNo('Table %1 does not exist.', TempPackTable."Table ID"));
            if not TempPackTable."Last Record Only" then begin
                Assert.IsTrue(TableExists(TempPackTable."Anchor Table ID"), StrSubstNo('Anchor table %1 does not exist.', TempPackTable."Anchor Table ID"));
                Assert.IsTrue(Field.Get(TempPackTable."Table ID", TempPackTable."Link Field No."), StrSubstNo('The link field of table %1 does not exist.', TempPackTable."Table ID"));
                if TempPackTable."Parent Table ID" <> 0 then begin
                    Assert.AreEqual(Field.Type::Integer, Field.Type, StrSubstNo('The link field of table %1 is not an entry number.', TempPackTable."Table ID"));
                    Assert.IsTrue(TempParent.Get(TempPackTable.Pack, TempPackTable."Parent Table ID"), StrSubstNo('The parent of table %1 is not part of the pack.', TempPackTable."Table ID"));
                end;
                if TempPackTable."Open Field No." <> 0 then begin
                    Field.Get(TempPackTable."Table ID", TempPackTable."Open Field No.");
                    Assert.AreEqual(Field.Type::Boolean, Field.Type, StrSubstNo('The open field of table %1 is not a Boolean.', TempPackTable."Table ID"));
                end;
            end;
        until TempPackTable.Next() = 0;
    end;

    local procedure Initialize(AnchorLimit: Integer; TotalLimit: Integer)
    begin
        Library.ClearData();
        TestPackTables.SetLimits(AnchorLimit, TotalLimit);
        if IsBound then
            exit;
        BindSubscription(TestPackTables);
        IsBound := true;
    end;

    local procedure InitializeWithCompany()
    begin
        Cleanup();
        Initialize(0, 0);
        Commit();
    end;

    local procedure CreateHeaderWithItem(HeaderCode: Code[20]; ItemNo: Code[20]) TestHeader: Record "Repro Test Header"
    var
        TestLine: Record "Repro Test Line";
    begin
        TestHeader := Library.CreateHeader(HeaderCode);
        Library.CreateItem(ItemNo, '');
        Library.CreateLine(HeaderCode, 10000, TestLine.Type::Item, ItemNo);
    end;

    local procedure CreateSetup(PrimaryKey: Code[10]) TestSetup: Record "Repro Test Setup"
    begin
        TestSetup.Init();
        TestSetup."Primary Key" := PrimaryKey;
        TestSetup.Insert(false);
    end;

    local procedure CreateKit(KitCode: Code[20]; RootRecord: Variant; SmallTableLimit: Integer; IncludeInventory: Boolean; IncludeOpenEntries: Boolean) ReproKit: Record "Repro Kit"
    begin
        ReproKit := Library.CreateKit(KitCode, RootRecord, SmallTableLimit);
        ReproKit."Include Inventory" := IncludeInventory;
        ReproKit."Include Open Entries" := IncludeOpenEntries;
        ReproKit.Modify(false);
    end;

    local procedure VerifyEntriesInCompany(TargetCompanyName: Text; TestEntry: Record "Repro Test Entry"; TestEntryDetail: Record "Repro Test Entry Detail")
    var
        TargetRef: RecordRef;
    begin
        TargetRef.Open(Database::"Repro Test Entry", false, TargetCompanyName);
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of entries in the new company.');
        Assert.IsTrue(TargetRef.GetBySystemId(TestEntry.SystemId), 'The entry has another system id in the new company.');
        Assert.AreEqual(TestEntry."Entry No.", TargetRef.Field(TestEntry.FieldNo("Entry No.")).Value(), 'The entry has another entry number.');
        Assert.AreEqual(TestEntry."Item No.", TargetRef.Field(TestEntry.FieldNo("Item No.")).Value(), 'The entry has another item.');
        TargetRef.Close();
        TargetRef.Open(Database::"Repro Test Entry Detail", false, TargetCompanyName);
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of details in the new company.');
        Assert.IsTrue(TargetRef.GetBySystemId(TestEntryDetail.SystemId), 'The detail has another system id in the new company.');
        Assert.AreEqual(TestEntryDetail."Entry No.", TargetRef.Field(TestEntryDetail.FieldNo("Entry No.")).Value(), 'The detail has another entry number.');
        Assert.AreEqual(TestEntryDetail."Test Entry No.", TargetRef.Field(TestEntryDetail.FieldNo("Test Entry No.")).Value(), 'The detail points to another entry.');
        TargetRef.Close();
    end;

    local procedure TableExists(TableID: Integer): Boolean
    var
        AllObj: Record AllObj;
    begin
        exit(AllObj.Get(AllObj."Object Type"::Table, TableID));
    end;

    local procedure Cleanup()
    begin
        Library.RemoveTestKit('TEST-PACK');
        Library.ClearData();
        Commit();
    end;
}
