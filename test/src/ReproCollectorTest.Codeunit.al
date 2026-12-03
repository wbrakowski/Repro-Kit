namespace ReproKit.Test;

using ReproKit;
using System.TestLibraries.Utilities;

codeunit 98611 "Repro Collector Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";

    [Test]
    procedure ReferenceIsFollowed()
    var
        TestHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        TestItem := Library.CreateItem('I1', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Item, 'I1');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestItem), 'The referenced item is missing.');
        Assert.AreEqual("Repro Kit Reason"::Reference, Library.ReasonInKit(TempReproKitRecord, TestItem), 'Wrong reason.');
    end;

    [Test]
    procedure BlankReferenceIsIgnored()
    var
        TestHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        TestItem := Library.CreateItem('I1', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Item, '');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestItem), 'An unrelated item was taken.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestLine), 'The line is missing.');
    end;

    [Test]
    procedure ConditionalRelationFollowsItemBranch()
    var
        TestHeader: Record "Repro Test Header";
        SameHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        SameHeader := Library.CreateHeader('SAME');
        TestItem := Library.CreateItem('SAME', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Item, 'SAME');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestItem), 'The item is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, SameHeader), 'The header branch was followed.');
    end;

    [Test]
    procedure ConditionalRelationFollowsHeaderBranch()
    var
        TestHeader: Record "Repro Test Header";
        SameHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        SameHeader := Library.CreateHeader('SAME');
        TestItem := Library.CreateItem('SAME', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Header, 'SAME');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, SameHeader), 'The header is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestItem), 'The item branch was followed.');
    end;

    [Test]
    procedure ConditionalRelationFollowsFilterBranch()
    var
        TestHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestSetup: Record "Repro Test Setup";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        TestItem := Library.CreateItem('SETUP', '');
        TestSetup.Init();
        TestSetup."Primary Key" := 'SETUP';
        TestSetup.Insert(false);
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Extra, 'SETUP');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestSetup), 'The setup record is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestItem), 'The item branch was followed.');
    end;

    [Test]
    procedure DetailsThroughPrimaryKeyAreTakenAndEntriesAreNot()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        SecondLine: Record "Repro Test Line";
        TestEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::" ", '');
        SecondLine := Library.CreateLine('H1', 20000, SecondLine.Type::" ", '');
        TestEntry.Init();
        TestEntry."Entry No." := 1;
        TestEntry."Header Code" := 'H1';
        TestEntry.Insert(false);
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestLine), 'The first line is missing.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, SecondLine), 'The second line is missing.');
        Assert.AreEqual("Repro Kit Reason"::Detail, Library.ReasonInKit(TempReproKitRecord, TestLine), 'Wrong reason.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestEntry), 'The entry was taken.');
    end;

    [Test]
    procedure LinkRecordIsTakenOnlyWhenOtherParentIsInKit()
    var
        TestHeader: Record "Repro Test Header";
        FirstItem: Record "Repro Test Item";
        SecondItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        FirstLink: Record "Repro Test Link";
        SecondLink: Record "Repro Test Link";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        FirstItem := Library.CreateItem('I1', '');
        SecondItem := Library.CreateItem('I2', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Item, 'I1');
        FirstLink.Init();
        FirstLink."Header Code" := 'H1';
        FirstLink."Item No." := 'I1';
        FirstLink.Insert(false);
        SecondLink.Init();
        SecondLink."Header Code" := 'H1';
        SecondLink."Item No." := 'I2';
        SecondLink.Insert(false);
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, FirstLink), 'The link to an item of the kit is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, SecondLink), 'The link to another item was taken.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, SecondItem), 'The other item was taken.');
    end;

    [Test]
    procedure CycleOfReferencesEnds()
    var
        FirstItem: Record "Repro Test Item";
        SecondItem: Record "Repro Test Item";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        Library.CreateItem('B', 'A');
        FirstItem := Library.CreateItem('A', 'B');
        SecondItem.Get('B');
        ReproKit := Library.CreateKit('T1', FirstItem, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, SecondItem), 'The second item is missing.');
        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Item");
        Assert.AreEqual(2, TempReproKitRecord.Count(), 'Wrong number of items.');
    end;

    [Test]
    procedure StepLimitSetsTruncated()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        LineNo: Integer;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        for LineNo := 1 to 1001 do
            TestLine := Library.CreateLine('H1', LineNo, TestLine.Type::" ", '');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        TempReproKitRecord.SetRange("Table ID", Database::"Repro Test Line");
        Assert.AreEqual(1000, TempReproKitRecord.Count(), 'The step limit was not applied.');
        ReproKitTable.Get('T1', Database::"Repro Test Line");
        Assert.IsTrue(ReproKitTable.Truncated, 'The line is not marked as truncated.');
    end;

    [Test]
    procedure SmallTableIsTakenAtTheLimit()
    var
        TestHeader: Record "Repro Test Header";
        FirstItem: Record "Repro Test Item";
        SecondItem: Record "Repro Test Item";
        ThirdItem: Record "Repro Test Item";
        TestEntry: Record "Repro Test Entry";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        FirstItem := Library.CreateItem('I1', '');
        SecondItem := Library.CreateItem('I2', '');
        ThirdItem := Library.CreateItem('I3', '');
        TestEntry.Init();
        TestEntry."Entry No." := 1;
        TestEntry.Insert(false);
        ReproKit := Library.CreateKit('T1', TestHeader, 3);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, FirstItem), 'The first item is missing.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, ThirdItem), 'The third item is missing.');
        Assert.AreEqual("Repro Kit Reason"::"Small Table", Library.ReasonInKit(TempReproKitRecord, SecondItem), 'Wrong reason.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestEntry), 'The size rule took an entry table.');
    end;

    [Test]
    procedure SmallTableIsNotTakenAboveTheLimit()
    var
        TestHeader: Record "Repro Test Header";
        FirstItem: Record "Repro Test Item";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        FirstItem := Library.CreateItem('I1', '');
        Library.CreateItem('I2', '');
        Library.CreateItem('I3', '');
        ReproKit := Library.CreateKit('T1', TestHeader, 2);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsFalse(Library.InKit(TempReproKitRecord, FirstItem), 'A table above the limit was taken.');
    end;

    [Test]
    procedure RootTableIsNotTakenCompletely()
    var
        TestHeader: Record "Repro Test Header";
        OtherHeader: Record "Repro Test Header";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        OtherHeader := Library.CreateHeader('H2');
        ReproKit := Library.CreateKit('T1', TestHeader, 100);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestHeader), 'The root record is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, OtherHeader), 'Another record of the root table was taken.');
    end;

    [Test]
    procedure SamePrimaryKeyNarrowsDetails()
    var
        QuoteHeader: Record "Repro Test Doc Header";
        OrderHeader: Record "Repro Test Doc Header";
        QuoteLine: Record "Repro Test Doc Line";
        OrderLine: Record "Repro Test Doc Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        CreateDocuments(QuoteHeader, OrderHeader, QuoteLine, OrderLine);
        ReproKit := Library.CreateKit('T1', OrderHeader, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, OrderLine), 'The line of the document is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, QuoteLine), 'The line of another document type was taken.');
    end;

    [Test]
    procedure SamePrimaryKeyNarrowsReferences()
    var
        QuoteHeader: Record "Repro Test Doc Header";
        OrderHeader: Record "Repro Test Doc Header";
        QuoteLine: Record "Repro Test Doc Line";
        OrderLine: Record "Repro Test Doc Line";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        Library.ClearData();
        CreateDocuments(QuoteHeader, OrderHeader, QuoteLine, OrderLine);
        ReproKit := Library.CreateKit('T1', OrderLine, 0);

        Library.CollectKit(ReproKit, TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, OrderHeader), 'The header of the document is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, QuoteHeader), 'The header of another document type was taken.');
    end;

    local procedure CreateDocuments(var QuoteHeader: Record "Repro Test Doc Header"; var OrderHeader: Record "Repro Test Doc Header"; var QuoteLine: Record "Repro Test Doc Line"; var OrderLine: Record "Repro Test Doc Line")
    begin
        QuoteHeader.Init();
        QuoteHeader."Document Type" := 'QUOTE';
        QuoteHeader."No." := '1';
        QuoteHeader.Insert(false);
        OrderHeader.Init();
        OrderHeader."Document Type" := 'ORDER';
        OrderHeader."No." := '1';
        OrderHeader.Insert(false);
        QuoteLine.Init();
        QuoteLine."Document Type" := 'QUOTE';
        QuoteLine."Document No." := '1';
        QuoteLine."Line No." := 10000;
        QuoteLine.Insert(false);
        OrderLine.Init();
        OrderLine."Document Type" := 'ORDER';
        OrderLine."Document No." := '1';
        OrderLine."Line No." := 10000;
        OrderLine.Insert(false);
    end;
}
