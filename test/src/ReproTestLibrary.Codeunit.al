namespace ReproKit.Test;

using ReproKit;
using System.Environment;

codeunit 98610 "Repro Test Library"
{
    var
        Collector: Codeunit "Repro Kit Collector";
        NotATestKitErr: Label 'The kit %1 is not a kit of the tests. Test kits with a company start with TEST-.', Comment = '%1=kit code';

    procedure ClearData()
    var
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        TestHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        TestLink: Record "Repro Test Link";
        TestEntry: Record "Repro Test Entry";
        TestEntryDetail: Record "Repro Test Entry Detail";
        TestSetup: Record "Repro Test Setup";
        TestDocHeader: Record "Repro Test Doc Header";
        TestDocLine: Record "Repro Test Doc Line";
        TestPerson: Record "Repro Test Person";
        TestPersonDoc: Record "Repro Test Person Doc";
        TestNamed: Record "Repro Test Named";
        TestUserSetup: Record "Repro Test User Setup";
        TestUserDoc: Record "Repro Test User Doc";
        TestUserLink: Record "Repro Test User Link";
        TestUserTeam: Record "Repro Test User Team";
        FieldRule: Record "Repro Kit Field Rule";
    begin
        TestPerson.DeleteAll(false);
        TestPersonDoc.DeleteAll(false);
        TestNamed.DeleteAll(false);
        TestUserSetup.DeleteAll(false);
        TestUserDoc.DeleteAll(false);
        TestUserLink.DeleteAll(false);
        TestUserTeam.DeleteAll(false);
        FieldRule.SetRange("Table ID", 98600, 98649);
        FieldRule.DeleteAll(false);
        TestHeader.DeleteAll(false);
        TestItem.DeleteAll(false);
        TestLine.DeleteAll(false);
        TestLink.DeleteAll(false);
        TestEntry.DeleteAll(false);
        TestEntryDetail.DeleteAll(false);
        TestSetup.DeleteAll(false);
        TestDocHeader.DeleteAll(false);
        TestDocLine.DeleteAll(false);
        // Only kits of the tests: their root record is in a test table. A kit of somebody else stays, whatever its code is.
        ReproKit.SetRange("Root Table ID", 98600, 98649);
        if ReproKit.FindSet() then
            repeat
                ReproKitTable.SetRange("Kit Code", ReproKit.Code);
                ReproKitTable.DeleteAll(false);
            until ReproKit.Next() = 0;
        ReproKit.DeleteAll(false);
    end;

    // Removes exactly the company and the register entry of one test kit, never a company of somebody else.
    procedure RemoveTestKit(KitCode: Code[20])
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
    begin
        if CopyStr(KitCode, 1, 5) <> 'TEST-' then
            Error(NotATestKitErr, KitCode);
        if Company.Get(CopyStr('REPRO-' + KitCode, 1, MaxStrLen(Company.Name))) then
            Company.Delete(false);
        if ReproKit.Get(KitCode) then
            ReproKit.Delete(false);
        ReproKitTable.SetRange("Kit Code", KitCode);
        ReproKitTable.DeleteAll(false);
    end;

    procedure CreateHeader(HeaderCode: Code[20]) TestHeader: Record "Repro Test Header"
    begin
        TestHeader.Init();
        TestHeader.Code := HeaderCode;
        TestHeader.Insert(false);
    end;

    procedure CreateItem(ItemNo: Code[20]; RelatedItemNo: Code[20]) TestItem: Record "Repro Test Item"
    begin
        TestItem.Init();
        TestItem."No." := ItemNo;
        TestItem."Related Item No." := RelatedItemNo;
        TestItem.Insert(false);
    end;

    procedure CreateLine(HeaderCode: Code[20]; LineNo: Integer; LineType: Enum "Repro Test Line Type"; No: Code[20]) TestLine: Record "Repro Test Line"
    begin
        TestLine.Init();
        TestLine."Header Code" := HeaderCode;
        TestLine."Line No." := LineNo;
        TestLine.Type := LineType;
        TestLine."No." := No;
        TestLine.Insert(false);
    end;

    procedure CreateEntry(EntryNo: Integer; ItemNo: Code[20]; IsOpen: Boolean) TestEntry: Record "Repro Test Entry"
    begin
        TestEntry.Init();
        TestEntry."Entry No." := EntryNo;
        TestEntry."Item No." := ItemNo;
        TestEntry.Open := IsOpen;
        TestEntry.Quantity := EntryNo;
        TestEntry.Insert(false);
    end;

    procedure CreateEntryDetail(EntryNo: Integer; TestEntryNo: Integer) TestEntryDetail: Record "Repro Test Entry Detail"
    begin
        TestEntryDetail.Init();
        TestEntryDetail."Entry No." := EntryNo;
        TestEntryDetail."Test Entry No." := TestEntryNo;
        TestEntryDetail.Amount := EntryNo;
        TestEntryDetail.Insert(false);
    end;

    procedure CreateKit(KitCode: Code[20]; RootRecord: Variant; SmallTableLimit: Integer) ReproKit: Record "Repro Kit"
    var
        RootRef: RecordRef;
    begin
        RootRef.GetTable(RootRecord);
        RootRef.SetRecFilter();
        ReproKit.Init();
        ReproKit.Code := KitCode;
        ReproKit."Root Table ID" := RootRef.Number();
        ReproKit."Root Filter" := CopyStr(RootRef.GetView(false), 1, MaxStrLen(ReproKit."Root Filter"));
        ReproKit."Small Table Limit" := SmallTableLimit;
        ReproKit.Insert(true);
    end;

    procedure CollectKit(var ReproKit: Record "Repro Kit"; var TempReproKitRecord: Record "Repro Kit Record" temporary)
    begin
        Collector.Collect(ReproKit);
        Collector.GetRecords(TempReproKitRecord);
    end;

    procedure InKit(var TempReproKitRecord: Record "Repro Kit Record" temporary; RecordVariant: Variant): Boolean
    var
        RecRef: RecordRef;
    begin
        RecRef.GetTable(RecordVariant);
        exit(TempReproKitRecord.Get(RecRef.Number(), RecRef.Field(RecRef.SystemIdNo()).Value()));
    end;

    procedure ReasonInKit(var TempReproKitRecord: Record "Repro Kit Record" temporary; RecordVariant: Variant): Enum "Repro Kit Reason"
    var
        RecRef: RecordRef;
    begin
        RecRef.GetTable(RecordVariant);
        TempReproKitRecord.Get(RecRef.Number(), RecRef.Field(RecRef.SystemIdNo()).Value());
        exit(TempReproKitRecord.Reason);
    end;
}
