namespace ReproKit;

using Microsoft.Finance.Dimension;
using System.Reflection;
using System.Threading;

codeunit 98506 "Repro Kit Collector"
{
    var
        TempTableLine: Record "Repro Kit Table" temporary;
        TempKitRecord: Record "Repro Kit Record" temporary;
        Reader: Codeunit "Repro Kit Relation Reader";
        Window: Dialog;
        DefaultDimensionTables: List of [Integer];
        PendingDetails: Dictionary of [Text, Integer];
        KitCode: Code[20];
        SmallTableLimit: Integer;
        RootTableID: Integer;
        RecordCount: Integer;
        ProcessedRecords: Integer;
        LastUpdate: DateTime;
        NoRootTableErr: Label 'Choose the table of the record the kit starts from.';
        NoRootFilterErr: Label 'Set a filter that selects the records the kit starts from.';
        NoRootRecordErr: Label 'No record matches the filter of the kit.';
        TooManyRootRecordsErr: Label 'The filter matches more than %1 records. Narrow it down.', Comment = '%1=maximum number of records';
        NoReadPermissionTxt: Label 'No permission to read the table.';
        ManyDimensionSetsTxt: Label 'More than %1 rows. All of them are taken so that dimension set ids stay valid.', Comment = '%1=number of rows';
        ProgressTxt: Label 'Reading the tables of the company...\Tables read: #1#####\Tables in total: #2#####', Locked = true;
        FollowingTxt: Label 'Collecting the records the kit needs...\Records processed: #1#######\Records in the kit: #2#######', Locked = true;
        RelationStepLimit: Integer;
        KitLimit: Integer;
        DimensionSetWarningLimit: Integer;
        MaxRootRecords: Integer;

    procedure Collect(var ReproKit: Record "Repro Kit")
    var
        ReproKitTable: Record "Repro Kit Table";
    begin
        Initialize(ReproKit);
        CheckRoot(ReproKit);
        AddRootRecords(ReproKit);
        AddDimensionSets();
        if SmallTableLimit > 0 then
            ReadCensus();
        FollowRelations();

        ReproKitTable.SetRange("Kit Code", KitCode);
        ReproKitTable.DeleteAll(false);
        if TempTableLine.FindSet() then
            repeat
                ReproKitTable := TempTableLine;
                ReproKitTable.Insert(false);
            until TempTableLine.Next() = 0;

        TempTableLine.SetFilter(Reason, '<>%1', TempTableLine.Reason::Skipped);
        ReproKit."No. of Tables" := TempTableLine.Count();
        ReproKit."No. of Records" := RecordCount;
        if ReproKit.Status <> ReproKit.Status::"Company Created" then
            ReproKit.Status := ReproKit.Status::Collected;
        ReproKit.Modify(false);
    end;

    procedure GetRecords(var TempResult: Record "Repro Kit Record" temporary)
    begin
        TempResult.Reset();
        TempResult.DeleteAll();
        if TempKitRecord.FindSet() then
            repeat
                TempResult := TempKitRecord;
                TempResult.Insert();
            until TempKitRecord.Next() = 0;
    end;

    local procedure Initialize(ReproKit: Record "Repro Kit")
    begin
        KitCode := ReproKit.Code;
        SmallTableLimit := ReproKit."Small Table Limit";
        RootTableID := ReproKit."Root Table ID";
        RelationStepLimit := 1000;
        KitLimit := 100000;
        DimensionSetWarningLimit := 100000;
        MaxRootRecords := 50;
        RecordCount := 0;
        Clear(PendingDetails);
        TempTableLine.Reset();
        TempTableLine.DeleteAll();
        TempKitRecord.Reset();
        TempKitRecord.DeleteAll();
    end;

    local procedure CheckRoot(ReproKit: Record "Repro Kit")
    var
        RootRef: RecordRef;
    begin
        if ReproKit."Root Table ID" = 0 then
            Error(NoRootTableErr);
        if ReproKit."Root Filter" = '' then
            Error(NoRootFilterErr);
        RootRef.Open(ReproKit."Root Table ID");
        RootRef.SetView(ReproKit."Root Filter");
        if RootRef.IsEmpty() then
            Error(NoRootRecordErr);
        if RootRef.Count() > MaxRootRecords then
            Error(TooManyRootRecordsErr, MaxRootRecords);
    end;

    local procedure AddRootRecords(ReproKit: Record "Repro Kit")
    var
        RootRef: RecordRef;
    begin
        RootRef.Open(ReproKit."Root Table ID");
        RootRef.SetView(ReproKit."Root Filter");
        RootRef.FindSet();
        repeat
            AddRecord(RootRef, "Repro Kit Reason"::Root, false);
        until RootRef.Next() = 0;
    end;

    local procedure ReadCensus()
    var
        TableMetadata: Record "Table Metadata";
        Records: Integer;
        TablesTotal: Integer;
        TablesRead: Integer;
        IsEntryTable: Boolean;
        CanRead: Boolean;
    begin
        TableMetadata.SetRange(TableType, TableMetadata.TableType::Normal);
        TableMetadata.SetRange(DataPerCompany, true);
        TableMetadata.SetFilter(ID, '<%1', 2000000000);
        TableMetadata.SetFilter(ObsoleteState, '<>%1', TableMetadata.ObsoleteState::Removed);
        TablesTotal := TableMetadata.Count();
        if GuiAllowed() then begin
            Window.Open(ProgressTxt);
            Window.Update(1, 0);
            Window.Update(2, TablesTotal);
            LastUpdate := CurrentDateTime();
        end;
        if TableMetadata.FindSet() then
            repeat
                TablesRead += 1;
                if GuiAllowed() and (CurrentDateTime() - LastUpdate > 300) then begin
                    Window.Update(1, TablesRead);
                    LastUpdate := CurrentDateTime();
                end;
                if IsDimensionSetTable(TableMetadata.ID) then
                    continue;
                Clear(Records);
                Clear(CanRead);
                Clear(IsEntryTable);
                if not TryCountRecords(TableMetadata.ID, Records, IsEntryTable, CanRead) then
                    AddSkippedLine(TableMetadata.ID, CopyStr(GetLastErrorText(), 1, 250))
                else
                    if not CanRead then
                        AddSkippedLine(TableMetadata.ID, NoReadPermissionTxt)
                    else
                        TakeTable(TableMetadata.ID, Records, IsEntryTable);
            until TableMetadata.Next() = 0;
        if GuiAllowed() then
            Window.Close();
    end;

    local procedure TakeTable(TableID: Integer; Records: Integer; IsEntryTable: Boolean)
    begin
        if Records = 0 then
            exit;
        if IsEntryTable or IsExcludedTable(TableID) or (TableID = RootTableID) or (Records > SmallTableLimit) then
            exit;
        TakeAll(TableID, "Repro Kit Reason"::"Small Table");
    end;

    local procedure AddDimensionSets()
    begin
        AddDimensionSetTable(Database::"Dimension Set Entry");
        AddDimensionSetTable(Database::"Dimension Set Tree Node");
    end;

    local procedure AddDimensionSetTable(TableID: Integer)
    var
        RecRef: RecordRef;
    begin
        RecRef.Open(TableID);
        if not RecRef.ReadPermission() then begin
            AddSkippedLine(TableID, NoReadPermissionTxt);
            exit;
        end;
        if RecRef.IsEmpty() then
            exit;
        TakeAll(TableID, "Repro Kit Reason"::"Dimension Set");
        if RecRef.Count() > DimensionSetWarningLimit then
            SetLineNote(TableID, StrSubstNo(ManyDimensionSetsTxt, DimensionSetWarningLimit));
    end;

    local procedure TakeAll(TableID: Integer; Reason: Enum "Repro Kit Reason")
    var
        RecRef: RecordRef;
    begin
        RecRef.Open(TableID);
        if RecRef.FindSet() then
            repeat
                AddRecord(RecRef, Reason, true);
            until RecRef.Next() = 0;
    end;

    local procedure FollowRelations()
    begin
        ProcessedRecords := 0;
        if GuiAllowed() then begin
            Window.Open(FollowingTxt);
            Window.Update(1, 0);
            Window.Update(2, RecordCount);
            LastUpdate := CurrentDateTime();
        end;
        repeat
            ProcessWorkList();
        until not ResolvePending();
        if GuiAllowed() then
            Window.Close();
    end;

    local procedure ProcessWorkList()
    var
        WorkRecord: Record "Repro Kit Record" temporary;
    begin
        WorkRecord.Copy(TempKitRecord, true);
        WorkRecord.SetRange(Processed, false);
        while WorkRecord.FindFirst() do begin
            TempKitRecord.Get(WorkRecord."Table ID", WorkRecord."Record System Id");
            TempKitRecord.Processed := true;
            TempKitRecord.Modify();
            ProcessRecord(WorkRecord."Table ID", WorkRecord."Record System Id");
            ProcessedRecords += 1;
            UpdateProgress();
        end;
    end;

    local procedure UpdateProgress()
    begin
        if not GuiAllowed() or (CurrentDateTime() - LastUpdate < 300) then
            exit;
        Window.Update(1, ProcessedRecords);
        Window.Update(2, RecordCount);
        LastUpdate := CurrentDateTime();
    end;

    local procedure ProcessRecord(TableID: Integer; SystemId: Guid)
    var
        SourceRef: RecordRef;
    begin
        SourceRef.Open(TableID);
        if not SourceRef.GetBySystemId(SystemId) then
            exit;
        FollowReferences(SourceRef);
        FollowDetails(SourceRef);
        FollowDefaultDimensions(SourceRef);
    end;

    local procedure FollowReferences(SourceRef: RecordRef)
    var
        TargetRef: RecordRef;
        FieldNos: List of [Integer];
        FieldNo: Integer;
    begin
        Reader.GetReferenceFields(SourceRef.Number(), FieldNos);
        foreach FieldNo in FieldNos do begin
            UpdateProgress();
            if not Reader.FindRelatedRecord(SourceRef, FieldNo, TargetRef) then
                continue;
            if IsTakenCompletely(TargetRef.Number()) then
                continue;
            AddRecord(TargetRef, "Repro Kit Reason"::Reference, false);
        end;
    end;

    local procedure FollowDetails(ParentRef: RecordRef)
    var
        ChildBuffer: Record "Table Relations Metadata" temporary;
    begin
        Reader.GetChildRelations(ParentRef.Number(), ChildBuffer);
        if ChildBuffer.FindSet() then
            repeat
                FollowChildRelation(ParentRef, ChildBuffer."Table ID", ChildBuffer."Field No.", ChildBuffer."Related Field No.");
            until ChildBuffer.Next() = 0;
    end;

    local procedure FollowChildRelation(ParentRef: RecordRef; ChildTableID: Integer; ChildFieldNo: Integer; ParentFieldNo: Integer)
    var
        ChildRef: RecordRef;
        Found: Boolean;
    begin
        if IsTakenCompletely(ChildTableID) or not Reader.IsPrimaryKeyField(ChildTableID, ChildFieldNo) then
            exit;
        if Reader.IsBlank(ParentRef.Field(ParentFieldNo)) then
            exit;
        ChildRef.Open(ChildTableID);
        if not TryFindChildren(ParentRef, ChildRef, ChildFieldNo, ParentFieldNo, Found) then
            exit;
        if Found then
            TakeChildren(ParentRef.Number(), ChildRef, ChildFieldNo);
    end;

    local procedure TakeChildren(ParentTableID: Integer; var ChildRef: RecordRef; ChildFieldNo: Integer)
    var
        RelatedTableID: Integer;
        RelatedFieldNo: Integer;
        Examined: Integer;
    begin
        repeat
            Examined += 1;
            UpdateProgress();
            if (Examined > RelationStepLimit) or (RecordCount >= KitLimit) then begin
                MarkTruncated(ChildRef.Number());
                exit;
            end;
            if not Reader.GetActiveRelation(ChildRef, ChildFieldNo, RelatedTableID, RelatedFieldNo) then
                continue;
            if RelatedTableID <> ParentTableID then
                continue;
            if OtherParentsAvailable(ChildRef, ChildFieldNo) then
                AddRecord(ChildRef, "Repro Kit Reason"::Detail, false)
            else
                AddPending(ChildRef, ChildFieldNo);
        until ChildRef.Next() = 0;
    end;

    local procedure AddPending(ChildRef: RecordRef; ChildFieldNo: Integer)
    var
        PendingKey: Text;
    begin
        if IsInKit(ChildRef) then
            exit;
        PendingKey := StrSubstNo('%1|%2', ChildRef.Number(), ChildRef.Field(ChildRef.SystemIdNo()).Value());
        if not PendingDetails.ContainsKey(PendingKey) then
            PendingDetails.Add(PendingKey, ChildFieldNo);
    end;

    // A link record waits until the record it points to besides its parent has entered the kit.
    local procedure ResolvePending(): Boolean
    var
        ChildRef: RecordRef;
        PendingKeys: List of [Text];
        Parts: List of [Text];
        PendingKey: Text;
        TableID: Integer;
        SystemId: Guid;
        Added: Boolean;
    begin
        PendingKeys := PendingDetails.Keys();
        foreach PendingKey in PendingKeys do begin
            UpdateProgress();
            Parts := PendingKey.Split('|');
            Evaluate(TableID, Parts.Get(1));
            Evaluate(SystemId, Parts.Get(2));
            ChildRef.Close();
            ChildRef.Open(TableID);
            if not ChildRef.GetBySystemId(SystemId) then begin
                PendingDetails.Remove(PendingKey);
                continue;
            end;
            if not OtherParentsAvailable(ChildRef, PendingDetails.Get(PendingKey)) then
                continue;
            PendingDetails.Remove(PendingKey);
            if AddRecord(ChildRef, "Repro Kit Reason"::Detail, false) then
                Added := true;
        end;
        exit(Added);
    end;

    local procedure OtherParentsAvailable(ChildRef: RecordRef; LinkFieldNo: Integer): Boolean
    var
        TargetRef: RecordRef;
        FieldNos: List of [Integer];
        FieldNo: Integer;
    begin
        Reader.GetPrimaryKeyFields(ChildRef.Number(), FieldNos);
        foreach FieldNo in FieldNos do begin
            if FieldNo = LinkFieldNo then
                continue;
            if not Reader.FindRelatedRecord(ChildRef, FieldNo, TargetRef) then
                continue;
            if not (IsTakenCompletely(TargetRef.Number()) or IsInKit(TargetRef)) then
                exit(false);
        end;
        exit(true);
    end;

    local procedure FollowDefaultDimensions(ParentRef: RecordRef)
    var
        DefaultDimension: Record "Default Dimension";
        DefaultDimensionRef: RecordRef;
        FieldRef: FieldRef;
        KeyRef: KeyRef;
        Examined: Integer;
    begin
        if not IsDefaultDimensionTable(ParentRef.Number()) then
            exit;
        if IsTakenCompletely(Database::"Default Dimension") then
            exit;
        KeyRef := ParentRef.KeyIndex(1);
        FieldRef := KeyRef.FieldIndex(KeyRef.FieldCount());
        DefaultDimension.SetRange("Table ID", ParentRef.Number());
        DefaultDimension.SetRange("No.", CopyStr(Format(FieldRef.Value()), 1, MaxStrLen(DefaultDimension."No.")));
        if not DefaultDimension.FindSet() then
            exit;
        repeat
            Examined += 1;
            if Examined > RelationStepLimit then begin
                MarkTruncated(Database::"Default Dimension");
                exit;
            end;
            DefaultDimensionRef.GetTable(DefaultDimension);
            AddRecord(DefaultDimensionRef, "Repro Kit Reason"::Detail, false);
        until DefaultDimension.Next() = 0;
    end;

    local procedure AddRecord(RecRef: RecordRef; Reason: Enum "Repro Kit Reason"; Processed: Boolean): Boolean
    var
        SystemId: Guid;
    begin
        SystemId := RecRef.Field(RecRef.SystemIdNo()).Value();
        if TempKitRecord.Get(RecRef.Number(), SystemId) then
            exit(false);
        TempKitRecord.Init();
        TempKitRecord."Table ID" := RecRef.Number();
        TempKitRecord."Record System Id" := SystemId;
        TempKitRecord.Reason := Reason;
        TempKitRecord.Processed := Processed;
        TempKitRecord.Insert();
        RecordCount += 1;
        GetLine(RecRef.Number(), Reason);
        TempTableLine."No. of Records" += 1;
        TempTableLine.Modify();
        exit(true);
    end;

    local procedure GetLine(TableID: Integer; Reason: Enum "Repro Kit Reason")
    var
        AllObjWithCaption: Record AllObjWithCaption;
    begin
        if TempTableLine.Get(KitCode, TableID) then
            exit;
        TempTableLine.Init();
        TempTableLine."Kit Code" := KitCode;
        TempTableLine."Table ID" := TableID;
        if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Table, TableID) then
            TempTableLine."Table Caption" := CopyStr(AllObjWithCaption."Object Caption", 1, MaxStrLen(TempTableLine."Table Caption"));
        TempTableLine.Reason := Reason;
        TempTableLine.Insert();
    end;

    local procedure AddSkippedLine(TableID: Integer; SkipReason: Text[250])
    begin
        GetLine(TableID, "Repro Kit Reason"::Skipped);
        TempTableLine."Skip Reason" := SkipReason;
        TempTableLine.Modify();
    end;

    local procedure SetLineNote(TableID: Integer; Note: Text)
    begin
        if not TempTableLine.Get(KitCode, TableID) then
            exit;
        TempTableLine."Skip Reason" := CopyStr(Note, 1, MaxStrLen(TempTableLine."Skip Reason"));
        TempTableLine.Modify();
    end;

    local procedure MarkTruncated(TableID: Integer)
    begin
        GetLine(TableID, "Repro Kit Reason"::Detail);
        TempTableLine.Truncated := true;
        TempTableLine.Modify();
    end;

    local procedure IsTakenCompletely(TableID: Integer): Boolean
    begin
        if not TempTableLine.Get(KitCode, TableID) then
            exit(false);
        exit(TempTableLine.Reason in ["Repro Kit Reason"::"Small Table", "Repro Kit Reason"::"Dimension Set", "Repro Kit Reason"::Skipped]);
    end;

    local procedure IsInKit(RecRef: RecordRef): Boolean
    begin
        exit(TempKitRecord.Get(RecRef.Number(), RecRef.Field(RecRef.SystemIdNo()).Value()));
    end;

    local procedure IsDimensionSetTable(TableID: Integer): Boolean
    begin
        exit(TableID in [Database::"Dimension Set Entry", Database::"Dimension Set Tree Node"]);
    end;

    local procedure IsExcludedTable(TableID: Integer): Boolean
    begin
        exit(TableID in [Database::"Job Queue Entry", Database::"Job Queue Log Entry", Database::"Repro Company Marker"]);
    end;

    local procedure IsDefaultDimensionTable(TableID: Integer): Boolean
    var
        TempAllObjWithCaption: Record AllObjWithCaption temporary;
        DimensionManagement: Codeunit DimensionManagement;
    begin
        if DefaultDimensionTables.Count() = 0 then begin
            DimensionManagement.DefaultDimObjectNoList(TempAllObjWithCaption);
            if TempAllObjWithCaption.FindSet() then
                repeat
                    DefaultDimensionTables.Add(TempAllObjWithCaption."Object ID");
                until TempAllObjWithCaption.Next() = 0;
        end;
        exit(DefaultDimensionTables.Contains(TableID));
    end;

    [TryFunction]
    local procedure TryCountRecords(TableID: Integer; var Records: Integer; var IsEntryTable: Boolean; var CanRead: Boolean)
    var
        RecRef: RecordRef;
        KeyRef: KeyRef;
        FieldRef: FieldRef;
    begin
        RecRef.Open(TableID);
        CanRead := RecRef.ReadPermission();
        if not CanRead then
            exit;
        RecRef.ReadIsolation(IsolationLevel::ReadUncommitted);
        Records := RecRef.Count();
        KeyRef := RecRef.KeyIndex(1);
        if KeyRef.FieldCount() <> 1 then
            exit;
        FieldRef := KeyRef.FieldIndex(1);
        IsEntryTable := FieldRef.Type() in [FieldType::Integer, FieldType::BigInteger];
    end;

    [TryFunction]
    local procedure TryFindChildren(ParentRef: RecordRef; var ChildRef: RecordRef; ChildFieldNo: Integer; ParentFieldNo: Integer; var Found: Boolean)
    begin
        ChildRef.Field(ChildFieldNo).SetRange(ParentRef.Field(ParentFieldNo).Value());
        Reader.ApplySamePrimaryKeyFilters(ParentRef, ChildRef, ChildFieldNo);
        Found := ChildRef.FindSet();
    end;
}
