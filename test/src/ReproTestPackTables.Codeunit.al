namespace ReproKit.Test;

using ReproKit;

// The entry packs know the standard ledger tables. A test must not touch them, so it puts its own tables in their place.
codeunit 98627 "Repro Test Pack Tables"
{
    EventSubscriberInstance = Manual;

    var
        AnchorLimit: Integer;
        TotalLimit: Integer;

    procedure SetLimits(NewAnchorLimit: Integer; NewTotalLimit: Integer)
    begin
        AnchorLimit := NewAnchorLimit;
        TotalLimit := NewTotalLimit;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Repro Kit Entry Packs", 'OnAfterGetPackTables', '', false, false)]
    local procedure UseTestTables(var TempTable: Record "Repro Kit Pack Table" temporary; var RecordsPerAnchor: Integer; var RecordsInTotal: Integer)
    var
        TestEntry: Record "Repro Test Entry";
        TestEntryDetail: Record "Repro Test Entry Detail";
        EntryPacks: Codeunit "Repro Kit Entry Packs";
        Pack: Enum "Repro Kit Entry Pack";
    begin
        TempTable.Reset();
        TempTable.DeleteAll();
        EntryPacks.AddPackTable(TempTable, Pack::Inventory, Database::"Repro Test Entry", Database::"Repro Test Item", TestEntry.FieldNo("Item No."), 0, 0);
        EntryPacks.AddPackTable(TempTable, Pack::Inventory, Database::"Repro Test Entry Detail", Database::"Repro Test Item", TestEntryDetail.FieldNo("Test Entry No."), Database::"Repro Test Entry", 0);
        EntryPacks.AddPackTable(TempTable, Pack::"Open Entries", Database::"Repro Test Entry", Database::"Repro Test Item", TestEntry.FieldNo("Item No."), 0, TestEntry.FieldNo(Open));
        EntryPacks.AddPackTable(TempTable, Pack::"Open Entries", Database::"Repro Test Entry Detail", Database::"Repro Test Item", TestEntryDetail.FieldNo("Test Entry No."), Database::"Repro Test Entry", 0);
        EntryPacks.AddLastRecordTable(TempTable, Pack::"Open Entries", Database::"Repro Test Setup");
        if AnchorLimit <> 0 then
            RecordsPerAnchor := AnchorLimit;
        RecordsInTotal := TotalLimit;
    end;
}
