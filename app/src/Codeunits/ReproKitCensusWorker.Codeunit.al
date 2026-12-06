namespace ReproKit;

using System.Reflection;

// Counts the records of tables in a session of its own, so that a session that dies only loses its part of the work.
codeunit 98532 "Repro Kit Census Worker"
{
    TableNo = "Repro Kit Census Chunk";

    var
        LogMgt: Codeunit "Repro Kit Log Mgt.";
        DiagnoseMode: Boolean;

    trigger OnRun()
    var
        Chunk: Record "Repro Kit Census Chunk";
        TableMetadata: Record "Table Metadata";
    begin
        DiagnoseMode := Rec.Diagnose;
        if DiagnoseMode then
            LogMgt.Enable();
        FilterTables(TableMetadata);
        TableMetadata.SetRange(ID, Rec."From Table ID", Rec."To Table ID");
        if TableMetadata.FindSet() then
            repeat
                // Committed before each table, so the chunk shows which table a dead session stopped at.
                Chunk.Get(Rec."Entry No.");
                Chunk."Current Table ID" := TableMetadata.ID;
                Chunk.Modify();
                Commit();
                StoreCount(Rec."Kit Code", TableMetadata.ID, Rec."Small Table Limit");
            until TableMetadata.Next() = 0;
        Chunk.Get(Rec."Entry No.");
        Chunk.Finished := true;
        Chunk.Modify();
        Commit();
    end;

    procedure FilterTables(var TableMetadata: Record "Table Metadata")
    begin
        TableMetadata.SetRange(TableType, TableMetadata.TableType::Normal);
        TableMetadata.SetRange(DataPerCompany, true);
        TableMetadata.SetFilter(ID, '<%1', 2000000000);
        TableMetadata.SetFilter(ObsoleteState, '<>%1', TableMetadata.ObsoleteState::Removed);
    end;

    procedure StoreCount(KitCode: Code[20]; TableID: Integer; SmallTableLimit: Integer)
    var
        Census: Record "Repro Kit Census";
        Records: Integer;
        IsEntryTable: Boolean;
        CanRead: Boolean;
    begin
        Census.Init();
        Census."Kit Code" := KitCode;
        Census."Table ID" := TableID;
        if CountTable(TableID, SmallTableLimit, Records, IsEntryTable, CanRead) then begin
            Census.Records := Records;
            Census."Is Entry Table" := IsEntryTable;
            Census."Can Read" := CanRead;
        end else begin
            Census.Failed := true;
            Census."Error Text" := CopyStr(GetLastErrorText(), 1, MaxStrLen(Census."Error Text"));
        end;
        Census.Insert();
    end;

    local procedure CountTable(TableID: Integer; SmallTableLimit: Integer; var Records: Integer; var IsEntryTable: Boolean; var CanRead: Boolean): Boolean
    var
        RecRef: RecordRef;
        Found: Boolean;
    begin
        LogStep(TableID, 'diagnose: start');
        if not TryOpen(TableID, RecRef) then
            exit(false);
        LogStep(TableID, 'diagnose: opened');
        if not TryReadPermission(RecRef, CanRead) then
            exit(false);
        LogStep(TableID, 'diagnose: permission checked');
        if not CanRead then
            exit(true);
        if not TryGetKeyInfo(RecRef, IsEntryTable) then
            exit(false);
        LogStep(TableID, 'diagnose: key read');
        if IsEntryTable then
            exit(true);
        if not TryReadFirst(RecRef, Found) then
            exit(false);
        LogStep(TableID, 'diagnose: first read');
        if not Found then
            exit(true);
        exit(TryReadNext(RecRef, SmallTableLimit, Records));
    end;

    local procedure LogStep(TableID: Integer; Description: Text)
    begin
        if DiagnoseMode then
            LogMgt.Log(TableID, Description);
    end;

    [TryFunction]
    local procedure TryOpen(TableID: Integer; var RecRef: RecordRef)
    begin
        RecRef.Open(TableID);
    end;

    [TryFunction]
    local procedure TryReadPermission(var RecRef: RecordRef; var CanRead: Boolean)
    begin
        CanRead := RecRef.ReadPermission();
    end;

    [TryFunction]
    local procedure TryGetKeyInfo(var RecRef: RecordRef; var IsEntryTable: Boolean)
    var
        KeyRef: KeyRef;
        FieldRef: FieldRef;
    begin
        KeyRef := RecRef.KeyIndex(1);
        if KeyRef.FieldCount() <> 1 then
            exit;
        FieldRef := KeyRef.FieldIndex(1);
        IsEntryTable := FieldRef.Type() in [FieldType::Integer, FieldType::BigInteger];
    end;

    [TryFunction]
    local procedure TryReadFirst(var RecRef: RecordRef; var Found: Boolean)
    begin
        RecRef.ReadIsolation(IsolationLevel::ReadUncommitted);
        Found := RecRef.FindFirst();
    end;

    // Reads at most one row more than the limit instead of counting all rows of large tables.
    [TryFunction]
    local procedure TryReadNext(var RecRef: RecordRef; SmallTableLimit: Integer; var Records: Integer)
    begin
        Records := 1 + RecRef.Next(SmallTableLimit);
    end;
}
