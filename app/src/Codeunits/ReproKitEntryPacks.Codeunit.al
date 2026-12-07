namespace ReproKit;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Purchases.Payables;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Receivables;
using Microsoft.Warehouse.Ledger;

codeunit 98547 "Repro Kit Entry Packs"
{
    Access = Internal;

    var
        TempPackTable: Record "Repro Kit Pack Table" temporary;
        TempAnchor: Record "Repro Kit Record" temporary;
        AnchorTables: List of [Integer];
        FilledPacks: List of [Integer];
        TooManyCount: Dictionary of [Integer, Integer];
        TooManyFirst: Dictionary of [Integer, Text];
        AnchorLimit: Integer;
        MaxRecords: Integer;
        Remaining: Integer;
        KitFull: Boolean;
        AnchorTok: Label '%1 %2', Locked = true;
        TooManyTxt: Label '%1 %2 has more than %3 records in this table and gets no entries.', Comment = '%1=caption of the anchor table, %2=number of the anchor record, %3=limit';
        TooManyMoreTxt: Label '%1 and %2 more have more than %3 records in this table and get no entries.', Comment = '%1=caption and number of the first anchor record, %2=number of further anchor records, %3=limit';
        PackLeftOutTxt: Label 'The pack %1 is left out because one of its tables cannot be read.', Comment = '%1=name of the entry pack';

    procedure Initialize(IncludeInventory: Boolean; IncludeOpenEntries: Boolean)
    begin
        TempPackTable.Reset();
        TempPackTable.DeleteAll(false);
        TempAnchor.Reset();
        TempAnchor.DeleteAll(false);
        Clear(AnchorTables);
        Clear(FilledPacks);
        Clear(TooManyCount);
        Clear(TooManyFirst);
        AnchorLimit := 10000;
        MaxRecords := 0;
        KitFull := false;
        if not (IncludeInventory or IncludeOpenEntries) then
            exit;
        GetStandardPackTables(TempPackTable);
        OnAfterGetPackTables(TempPackTable, AnchorLimit, MaxRecords);
        TempPackTable.Reset();
        RemovePack("Repro Kit Entry Pack"::Inventory, IncludeInventory);
        RemovePack("Repro Kit Entry Pack"::"Open Entries", IncludeOpenEntries);
        FindAnchorTables();
    end;

    procedure IsActive(): Boolean
    begin
        exit(AnchorTables.Count() > 0);
    end;

    procedure IsAnchorTable(TableID: Integer): Boolean
    begin
        exit(AnchorTables.Contains(TableID));
    end;

    // A record of a small table is in the kit anyway. It only gets entries when the kit points to it.
    procedure NoteUsedRecord(RecRef: RecordRef)
    begin
        if not AnchorTables.Contains(RecRef.Number()) then
            exit;
        NoteAnchor(RecRef.Number(), RecRef.Field(RecRef.SystemIdNo()).Value());
    end;

    procedure Collect(var TempKitRecord: Record "Repro Kit Record" temporary; Capacity: Integer; var TempResult: Record "Repro Kit Record" temporary; var TempLine: Record "Repro Kit Table" temporary)
    begin
        if not IsActive() then
            exit;
        RemoveUnreadablePacks(TempLine);
        NoteUsedKitRecords(TempKitRecord);
        Remaining := GetRoom(Capacity);
        TempAnchor.Reset();
        if TempAnchor.FindSet() then
            repeat
                // A record a small detail table points to can be missing in the kit. Then it gets no entries either.
                if TempKitRecord.Get(TempAnchor."Table ID", TempAnchor."Record System Id") then
                    CollectAnchor(TempAnchor."Table ID", TempAnchor."Record System Id", TempResult, TempLine);
            until TempAnchor.Next() = 0;
        AddLastRecords(TempResult);
    end;

    local procedure GetRoom(Capacity: Integer): Integer
    begin
        if Capacity < 0 then
            Capacity := 0;
        if (MaxRecords > 0) and (MaxRecords < Capacity) then
            exit(MaxRecords);
        exit(Capacity);
    end;

    procedure GetStandardPackTables(var TempTable: Record "Repro Kit Pack Table" temporary)
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        ValueEntry: Record "Value Entry";
        WarehouseEntry: Record "Warehouse Entry";
        ItemApplicationEntry: Record "Item Application Entry";
        CustLedgerEntry: Record "Cust. Ledger Entry";
        DetailedCustLedgEntry: Record "Detailed Cust. Ledg. Entry";
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        DetailedVendorLedgEntry: Record "Detailed Vendor Ledg. Entry";
        Pack: Enum "Repro Kit Entry Pack";
    begin
        AddPackTable(TempTable, Pack::Inventory, Database::"Item Ledger Entry", Database::Item, ItemLedgerEntry.FieldNo("Item No."), 0, 0);
        AddPackTable(TempTable, Pack::Inventory, Database::"Value Entry", Database::Item, ValueEntry.FieldNo("Item No."), 0, 0);
        AddPackTable(TempTable, Pack::Inventory, Database::"Warehouse Entry", Database::Item, WarehouseEntry.FieldNo("Item No."), 0, 0);
        AddPackTable(TempTable, Pack::Inventory, Database::"Item Application Entry", Database::Item, ItemApplicationEntry.FieldNo("Item Ledger Entry No."), Database::"Item Ledger Entry", 0);
        AddPackTable(TempTable, Pack::"Open Entries", Database::"Cust. Ledger Entry", Database::Customer, CustLedgerEntry.FieldNo("Customer No."), 0, CustLedgerEntry.FieldNo(Open));
        AddPackTable(TempTable, Pack::"Open Entries", Database::"Detailed Cust. Ledg. Entry", Database::Customer, DetailedCustLedgEntry.FieldNo("Cust. Ledger Entry No."), Database::"Cust. Ledger Entry", 0);
        AddPackTable(TempTable, Pack::"Open Entries", Database::"Vendor Ledger Entry", Database::Vendor, VendorLedgerEntry.FieldNo("Vendor No."), 0, VendorLedgerEntry.FieldNo(Open));
        AddPackTable(TempTable, Pack::"Open Entries", Database::"Detailed Vendor Ledg. Entry", Database::Vendor, DetailedVendorLedgEntry.FieldNo("Vendor Ledger Entry No."), Database::"Vendor Ledger Entry", 0);
        // Customer and vendor entries take the number of the next G/L entry, so the last G/L entry has to be there.
        AddLastRecordTable(TempTable, Pack::"Open Entries", Database::"G/L Entry");
    end;

    procedure AddPackTable(var TempTable: Record "Repro Kit Pack Table" temporary; Pack: Enum "Repro Kit Entry Pack"; TableID: Integer; AnchorTableID: Integer; LinkFieldNo: Integer; ParentTableID: Integer; OpenFieldNo: Integer)
    begin
        TempTable.Init();
        TempTable.Pack := Pack;
        TempTable."Table ID" := TableID;
        TempTable."Anchor Table ID" := AnchorTableID;
        TempTable."Link Field No." := LinkFieldNo;
        TempTable."Parent Table ID" := ParentTableID;
        TempTable."Open Field No." := OpenFieldNo;
        TempTable.Insert(false);
    end;

    procedure AddLastRecordTable(var TempTable: Record "Repro Kit Pack Table" temporary; Pack: Enum "Repro Kit Entry Pack"; TableID: Integer)
    begin
        TempTable.Init();
        TempTable.Pack := Pack;
        TempTable."Table ID" := TableID;
        TempTable."Last Record Only" := true;
        TempTable.Insert(false);
    end;

    // The test app replaces the standard tables by its own ones and lowers the limits.
    [InternalEvent(false)]
    local procedure OnAfterGetPackTables(var TempTable: Record "Repro Kit Pack Table" temporary; var RecordsPerAnchor: Integer; var RecordsInTotal: Integer)
    begin
    end;

    // A pack with a table that cannot be read would give a wrong quantity or balance, so it is left out as a whole.
    local procedure RemoveUnreadablePacks(var TempLine: Record "Repro Kit Table" temporary)
    var
        RecRef: RecordRef;
        Packs: List of [Integer];
        PackNo: Integer;
    begin
        TempPackTable.Reset();
        if TempPackTable.FindSet() then
            repeat
                RecRef.Close();
                RecRef.Open(TempPackTable."Table ID");
                if not RecRef.ReadPermission() then begin
                    GetLine(TempPackTable."Table ID", TempLine);
                    TempLine.Reason := TempLine.Reason::Skipped;
                    TempLine.Modify(false);
                    if not Packs.Contains(TempPackTable.Pack.AsInteger()) then
                        Packs.Add(TempPackTable.Pack.AsInteger());
                end;
            until TempPackTable.Next() = 0;
        foreach PackNo in Packs do begin
            NotePackLeftOut(Enum::"Repro Kit Entry Pack".FromInteger(PackNo), TempLine);
            RemovePack(Enum::"Repro Kit Entry Pack".FromInteger(PackNo), false);
        end;
    end;

    // The readable tables of the pack say why they have no entries.
    local procedure NotePackLeftOut(Pack: Enum "Repro Kit Entry Pack"; var TempLine: Record "Repro Kit Table" temporary)
    begin
        TempPackTable.Reset();
        TempPackTable.SetRange(Pack, Pack);
        if TempPackTable.FindSet() then
            repeat
                GetLine(TempPackTable."Table ID", TempLine);
                if TempLine.Reason <> TempLine.Reason::Skipped then
                    SetNote(TempPackTable."Table ID", StrSubstNo(PackLeftOutTxt, Pack), TempLine);
            until TempPackTable.Next() = 0;
        TempPackTable.Reset();
    end;

    local procedure RemovePack(Pack: Enum "Repro Kit Entry Pack"; Included: Boolean)
    begin
        if Included then
            exit;
        TempPackTable.Reset();
        TempPackTable.SetRange(Pack, Pack);
        TempPackTable.DeleteAll(false);
        TempPackTable.Reset();
    end;

    local procedure FindAnchorTables()
    begin
        TempPackTable.Reset();
        TempPackTable.SetFilter("Anchor Table ID", '<>%1', 0);
        if TempPackTable.FindSet() then
            repeat
                if not AnchorTables.Contains(TempPackTable."Anchor Table ID") then
                    AnchorTables.Add(TempPackTable."Anchor Table ID");
            until TempPackTable.Next() = 0;
        TempPackTable.Reset();
    end;

    local procedure NoteAnchor(TableID: Integer; SystemId: Guid)
    begin
        if TempAnchor.Get(TableID, SystemId) then
            exit;
        TempAnchor.Init();
        TempAnchor."Table ID" := TableID;
        TempAnchor."Record System Id" := SystemId;
        TempAnchor.Insert(false);
    end;

    // Records taken as root, reference or detail are used by the kit. Records of small tables are not, they are all there.
    local procedure NoteUsedKitRecords(var TempKitRecord: Record "Repro Kit Record" temporary)
    var
        TempUsed: Record "Repro Kit Record" temporary;
        AnchorTableID: Integer;
    begin
        TempUsed.Copy(TempKitRecord, true);
        TempUsed.Reset();
        TempUsed.SetFilter(Reason, '%1|%2|%3', TempUsed.Reason::Root, TempUsed.Reason::Reference, TempUsed.Reason::Detail);
        foreach AnchorTableID in AnchorTables do begin
            TempUsed.SetRange("Table ID", AnchorTableID);
            if TempUsed.FindSet() then
                repeat
                    NoteAnchor(AnchorTableID, TempUsed."Record System Id");
                until TempUsed.Next() = 0;
        end;
    end;

    local procedure CollectAnchor(AnchorTableID: Integer; SystemId: Guid; var TempResult: Record "Repro Kit Record" temporary; var TempLine: Record "Repro Kit Table" temporary)
    var
        AnchorRef: RecordRef;
        Packs: List of [Integer];
        PackNo: Integer;
    begin
        AnchorRef.Open(AnchorTableID);
        if not AnchorRef.GetBySystemId(SystemId) then
            exit;
        TempPackTable.Reset();
        TempPackTable.SetRange("Anchor Table ID", AnchorTableID);
        if TempPackTable.FindSet() then
            repeat
                if not Packs.Contains(TempPackTable.Pack.AsInteger()) then
                    Packs.Add(TempPackTable.Pack.AsInteger());
            until TempPackTable.Next() = 0;
        foreach PackNo in Packs do
            CollectPack(Enum::"Repro Kit Entry Pack".FromInteger(PackNo), AnchorRef, TempResult, TempLine);
    end;

    // All entries of one anchor record or none: a part of them would give a wrong quantity or balance.
    local procedure CollectPack(Pack: Enum "Repro Kit Entry Pack"; AnchorRef: RecordRef; var TempResult: Record "Repro Kit Record" temporary; var TempLine: Record "Repro Kit Table" temporary)
    var
        TempBuffer: Record "Repro Kit Record" temporary;
        TooManyTableID: Integer;
    begin
        if KitFull then begin
            MarkTruncated(Pack, AnchorRef.Number(), TempLine);
            exit;
        end;
        TooManyTableID := ReadPack(Pack, AnchorRef, TempBuffer);
        if TooManyTableID <> 0 then begin
            NoteTooMany(TooManyTableID, AnchorRef, TempLine);
            exit;
        end;
        if TempBuffer.IsEmpty() then
            exit;
        if TempBuffer.Count() > Remaining then begin
            KitFull := true;
            MarkTruncated(Pack, AnchorRef.Number(), TempLine);
            exit;
        end;
        TakeBuffer(Pack, TempBuffer, TempResult);
    end;

    local procedure TakeBuffer(Pack: Enum "Repro Kit Entry Pack"; var TempBuffer: Record "Repro Kit Record" temporary; var TempResult: Record "Repro Kit Record" temporary)
    begin
        Remaining -= TempBuffer.Count();
        if not FilledPacks.Contains(Pack.AsInteger()) then
            FilledPacks.Add(Pack.AsInteger());
        if TempBuffer.FindSet() then
            repeat
                AddToBuffer(TempResult, TempBuffer."Table ID", TempBuffer."Record System Id");
            until TempBuffer.Next() = 0;
    end;

    // Returns the table that has more records than allowed for this anchor record, or 0.
    local procedure ReadPack(Pack: Enum "Repro Kit Entry Pack"; AnchorRef: RecordRef; var TempBuffer: Record "Repro Kit Record" temporary): Integer
    var
        TableIds: List of [Integer];
        EntryKeys: List of [Text];
        TableID: Integer;
        TooManyTableID: Integer;
    begin
        GetPackTableIds(Pack, AnchorRef.Number(), 0, TableIds);
        foreach TableID in TableIds do
            if TempPackTable.Get(Pack, TableID) then begin
                Clear(EntryKeys);
                if not ReadEntries(TempPackTable, AnchorRef, TempBuffer, EntryKeys) then
                    exit(TableID);
                TooManyTableID := ReadChildTables(Pack, AnchorRef.Number(), TableID, EntryKeys, TempBuffer);
                if TooManyTableID <> 0 then
                    exit(TooManyTableID);
            end;
        exit(0);
    end;

    local procedure ReadChildTables(Pack: Enum "Repro Kit Entry Pack"; AnchorTableID: Integer; ParentTableID: Integer; ParentKeys: List of [Text]; var TempBuffer: Record "Repro Kit Record" temporary): Integer
    var
        ChildIds: List of [Integer];
        ChildID: Integer;
    begin
        GetPackTableIds(Pack, AnchorTableID, ParentTableID, ChildIds);
        foreach ChildID in ChildIds do
            if TempPackTable.Get(Pack, ChildID) then
                if not ReadChildren(TempPackTable, ParentKeys, TempBuffer) then
                    exit(ChildID);
        exit(0);
    end;

    local procedure GetPackTableIds(Pack: Enum "Repro Kit Entry Pack"; AnchorTableID: Integer; ParentTableID: Integer; var TableIds: List of [Integer])
    begin
        Clear(TableIds);
        TempPackTable.Reset();
        TempPackTable.SetRange(Pack, Pack);
        TempPackTable.SetRange("Anchor Table ID", AnchorTableID);
        TempPackTable.SetRange("Parent Table ID", ParentTableID);
        if TempPackTable.FindSet() then
            repeat
                TableIds.Add(TempPackTable."Table ID");
            until TempPackTable.Next() = 0;
        TempPackTable.Reset();
    end;

    local procedure ReadEntries(PackTable: Record "Repro Kit Pack Table"; AnchorRef: RecordRef; var TempBuffer: Record "Repro Kit Record" temporary; var EntryKeys: List of [Text]): Boolean
    var
        EntryRef: RecordRef;
        KeyRef: KeyRef;
        Records: Integer;
    begin
        EntryRef.Open(PackTable."Table ID");
        KeyRef := AnchorRef.KeyIndex(1);
        EntryRef.Field(PackTable."Link Field No.").SetRange(KeyRef.FieldIndex(1).Value());
        if PackTable."Open Field No." <> 0 then
            EntryRef.Field(PackTable."Open Field No.").SetRange(true);
        exit(AddEntries(EntryRef, TempBuffer, Records, EntryKeys));
    end;

    // The link to a parent entry is its entry number. The children of many entries are read in blocks,
    // one query per entry would be thousands of them.
    local procedure ReadChildren(PackTable: Record "Repro Kit Pack Table"; ParentKeys: List of [Text]; var TempBuffer: Record "Repro Kit Record" temporary): Boolean
    var
        ChildRef: RecordRef;
        LinkRef: FieldRef;
        ChildKeys: List of [Text];
        KeyFilter: Text;
        Index: Integer;
        Records: Integer;
    begin
        ChildRef.Open(PackTable."Table ID");
        LinkRef := ChildRef.Field(PackTable."Link Field No.");
        for Index := 1 to ParentKeys.Count() do begin
            KeyFilter += '|' + ParentKeys.Get(Index);
            if (Index mod 200 = 0) or (Index = ParentKeys.Count()) then begin
                LinkRef.SetFilter(DelStr(KeyFilter, 1, 1));
                if not AddEntries(ChildRef, TempBuffer, Records, ChildKeys) then
                    exit(false);
                KeyFilter := '';
            end;
        end;
        exit(true);
    end;

    local procedure AddEntries(var EntryRef: RecordRef; var TempBuffer: Record "Repro Kit Record" temporary; var Records: Integer; var EntryKeys: List of [Text]): Boolean
    var
        KeyRef: KeyRef;
        KeyFieldNo: Integer;
    begin
        EntryRef.ReadIsolation(IsolationLevel::ReadUncommitted);
        KeyRef := EntryRef.KeyIndex(1);
        KeyFieldNo := KeyRef.FieldIndex(1).Number();
        EntryRef.SetLoadFields(KeyFieldNo);
        if not EntryRef.FindSet() then
            exit(true);
        repeat
            Records += 1;
            if Records > AnchorLimit then
                exit(false);
            AddToBuffer(TempBuffer, EntryRef.Number(), EntryRef.Field(EntryRef.SystemIdNo()).Value());
            EntryKeys.Add(Format(EntryRef.Field(KeyFieldNo).Value(), 0, 9));
        until EntryRef.Next() = 0;
        exit(true);
    end;

    local procedure AddLastRecords(var TempResult: Record "Repro Kit Record" temporary)
    var
        RecRef: RecordRef;
        TableIds: List of [Integer];
        TableID: Integer;
    begin
        TempPackTable.Reset();
        TempPackTable.SetRange("Last Record Only", true);
        if TempPackTable.FindSet() then
            repeat
                if FilledPacks.Contains(TempPackTable.Pack.AsInteger()) then
                    TableIds.Add(TempPackTable."Table ID");
            until TempPackTable.Next() = 0;
        TempPackTable.Reset();
        foreach TableID in TableIds do begin
            RecRef.Close();
            RecRef.Open(TableID);
            RecRef.ReadIsolation(IsolationLevel::ReadUncommitted);
            if RecRef.FindLast() then
                AddToBuffer(TempResult, TableID, RecRef.Field(RecRef.SystemIdNo()).Value());
        end;
    end;

    local procedure AddToBuffer(var TempBuffer: Record "Repro Kit Record" temporary; TableID: Integer; SystemId: Guid)
    begin
        if TempBuffer.Get(TableID, SystemId) then
            exit;
        TempBuffer.Init();
        TempBuffer."Table ID" := TableID;
        TempBuffer."Record System Id" := SystemId;
        TempBuffer.Reason := TempBuffer.Reason::"Entry Pack";
        TempBuffer.Processed := true;
        TempBuffer.Insert(false);
    end;

    local procedure MarkTruncated(Pack: Enum "Repro Kit Entry Pack"; AnchorTableID: Integer; var TempLine: Record "Repro Kit Table" temporary)
    var
        TableIds: List of [Integer];
        TableID: Integer;
    begin
        GetPackTableIds(Pack, AnchorTableID, 0, TableIds);
        foreach TableID in TableIds do begin
            GetLine(TableID, TempLine);
            TempLine.Truncated := true;
            TempLine.Modify(false);
        end;
    end;

    // The note names the first record above the limit and counts the others.
    local procedure NoteTooMany(TableID: Integer; AnchorRef: RecordRef; var TempLine: Record "Repro Kit Table" temporary)
    var
        FirstAnchor: Text;
        Anchors: Integer;
    begin
        if TooManyCount.Get(TableID, Anchors) then;
        Anchors += 1;
        TooManyCount.Set(TableID, Anchors);
        if Anchors = 1 then begin
            TooManyFirst.Set(TableID, StrSubstNo(AnchorTok, AnchorRef.Caption(), GetKeyValue(AnchorRef)));
            SetNote(TableID, StrSubstNo(TooManyTxt, AnchorRef.Caption(), GetKeyValue(AnchorRef), AnchorLimit), TempLine);
            exit;
        end;
        FirstAnchor := TooManyFirst.Get(TableID);
        GetLine(TableID, TempLine);
        if not TempLine."Skip Reason".StartsWith(FirstAnchor) then
            exit;
        TempLine."Skip Reason" := CopyStr(StrSubstNo(TooManyMoreTxt, FirstAnchor, Anchors - 1, AnchorLimit), 1, MaxStrLen(TempLine."Skip Reason"));
        TempLine.Modify(false);
    end;

    local procedure SetNote(TableID: Integer; Note: Text; var TempLine: Record "Repro Kit Table" temporary)
    begin
        GetLine(TableID, TempLine);
        if TempLine."Skip Reason" <> '' then
            exit;
        TempLine."Skip Reason" := CopyStr(Note, 1, MaxStrLen(TempLine."Skip Reason"));
        TempLine.Modify(false);
    end;

    local procedure GetLine(TableID: Integer; var TempLine: Record "Repro Kit Table" temporary)
    begin
        if TempLine.Get('', TableID) then
            exit;
        TempLine.Init();
        TempLine."Kit Code" := '';
        TempLine."Table ID" := TableID;
        TempLine.Reason := TempLine.Reason::"Entry Pack";
        TempLine.Insert(false);
    end;

    local procedure GetKeyValue(AnchorRef: RecordRef): Text
    var
        KeyRef: KeyRef;
    begin
        KeyRef := AnchorRef.KeyIndex(1);
        exit(Format(KeyRef.FieldIndex(1).Value()));
    end;
}
