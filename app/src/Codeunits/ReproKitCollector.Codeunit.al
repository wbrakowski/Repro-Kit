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
        EntryPacks: Codeunit "Repro Kit Entry Packs";
        LogMgt: Codeunit "Repro Kit Log Mgt.";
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
        WorkerStoppedTxt: Label 'The session that read this table stopped. The table is skipped.';
        SessionErr: Label 'The tables of the company could not be counted in a session of their own.';
        ManyDimensionSetsTxt: Label 'More than %1 rows. All of them are taken so that dimension set ids stay valid.', Comment = '%1=number of rows';
        DetailsNotCheckedTxt: Label 'A record has more than %1 records in this table. Only the first %1 were checked for the entry packs, so records used by the others can have no entries.', Comment = '%1=number of records';
        ProgressTxt: Label 'Reading the tables of the company...\Tables read: #1#####\Tables in total: #2#####\Current table: #3#####', Locked = true;
        FollowingTxt: Label 'Collecting the records the kit needs...\Records processed: #1#######\Records in the kit: #2#######', Locked = true;
        RelationStepLimit: Integer;
        KitLimit: Integer;
        DimensionSetWarningLimit: Integer;
        MaxRootRecords: Integer;
        Background: Boolean;
        Inline: Boolean;
        DiagnosedTables: Integer;
        SkippedHintTxt: Label 'These tables are not part of the kit:\%1 without read permission\%2 could not be read because the session stopped.\The table list shows them with the reason Skipped.', Comment = '%1=number of tables, %2=number of tables';
        CollectingTxt: Label 'Collecting the records the kit needs...\Step: #1##########\Table: #2#####', Locked = true;
        CollectSessionErr: Label 'The collection could not be started in a session of its own.';
        CollectStoppedErr: Label 'The session that collects the records stopped. The log shows the last step.';

    procedure Collect(var ReproKit: Record "Repro Kit")
    var
        UseSession: Boolean;
    begin
        UseSession := GuiAllowed() and not Background;
        if UseSession then
            OnBeforeCollect(UseSession);
        Inline := not UseSession and not Background;
        LogMgt.Suppress(Inline);
        if UseSession then
            CollectInBackground(ReproKit)
        else
            DoCollect(ReproKit);
    end;

    // Sessions and commits are not possible in a test run, so a test can choose to collect in the calling session.
    [IntegrationEvent(false, false)]
    local procedure OnBeforeCollect(var UseSession: Boolean)
    begin
    end;

    procedure RunInBackground(var ReproKit: Record "Repro Kit")
    begin
        Background := true;
        LogMgt.Enable();
        DoCollect(ReproKit);
        StoreRecords();
    end;

    // The web client session only waits, so that a stopped collection does not take the user session with it.
    local procedure CollectInBackground(var ReproKit: Record "Repro Kit")
    var
        Run: Record "Repro Kit Run";
        SessionId: Integer;
    begin
        KitCode := ReproKit.Code;
        if Run.Get(KitCode) then
            Run.Delete();
        Run.Init();
        Run."Kit Code" := KitCode;
        Run.Insert();
        Commit();
        if not StartSession(SessionId, Codeunit::"Repro Kit Collect Worker", CompanyName(), ReproKit) then
            Error(CollectSessionErr);
        WaitForRun(Run, SessionId);
        ReproKit.Get(KitCode);
        LoadRecords();
        ShowSkippedHint();
    end;

    local procedure ShowSkippedHint()
    var
        TableLine: Record "Repro Kit Table";
        NoPermission: Integer;
        Stopped: Integer;
    begin
        TableLine.SetRange("Kit Code", KitCode);
        TableLine.SetRange(Reason, TableLine.Reason::Skipped);
        TableLine.SetRange("Skip Reason", NoReadPermissionTxt);
        NoPermission := TableLine.Count();
        TableLine.SetRange("Skip Reason", WorkerStoppedTxt);
        Stopped := TableLine.Count();
        if (NoPermission > 0) or (Stopped > 0) then
            Message(SkippedHintTxt, NoPermission, Stopped);
    end;

    local procedure WaitForRun(var Run: Record "Repro Kit Run"; SessionId: Integer)
    var
        LogEntry: Record "Repro Kit Log";
        Started: DateTime;
    begin
        Window.Open(CollectingTxt);
        Started := CurrentDateTime();
        repeat
            Sleep(500);
            Commit();
            Run.Get(Run."Kit Code");
            if Run.Finished then
                break;
            if LogEntry.FindLast() then begin
                Window.Update(1, LogEntry.Message);
                Window.Update(2, LogEntry."Table ID");
            end;
            if CurrentDateTime() - Started > 3600000 then begin
                StopSession(SessionId);
                break;
            end;
        until not IsSessionActive(SessionId);
        Window.Close();
        Run.Get(Run."Kit Code");
        if Run.Failed then
            Error(Run."Error Text");
        if not Run.Finished then
            Error(CollectStoppedErr);
        Run.Delete();
    end;

    local procedure StoreRecords()
    var
        WorkRecord: Record "Repro Kit Work Record";
    begin
        WorkRecord.SetRange("Kit Code", KitCode);
        WorkRecord.DeleteAll();
        TempKitRecord.Reset();
        if TempKitRecord.FindSet() then
            repeat
                WorkRecord.Init();
                WorkRecord."Kit Code" := KitCode;
                WorkRecord."Table ID" := TempKitRecord."Table ID";
                WorkRecord."Record System Id" := TempKitRecord."Record System Id";
                WorkRecord.Reason := TempKitRecord.Reason;
                WorkRecord.Insert();
            until TempKitRecord.Next() = 0;
    end;

    local procedure LoadRecords()
    var
        WorkRecord: Record "Repro Kit Work Record";
    begin
        TempKitRecord.Reset();
        TempKitRecord.DeleteAll();
        WorkRecord.SetRange("Kit Code", KitCode);
        if WorkRecord.FindSet() then
            repeat
                TempKitRecord.Init();
                TempKitRecord."Table ID" := WorkRecord."Table ID";
                TempKitRecord."Record System Id" := WorkRecord."Record System Id";
                TempKitRecord.Reason := WorkRecord.Reason;
                TempKitRecord.Processed := true;
                TempKitRecord.Insert();
            until WorkRecord.Next() = 0;
        WorkRecord.DeleteAll();
    end;

    local procedure DoCollect(var ReproKit: Record "Repro Kit")
    var
        ReproKitTable: Record "Repro Kit Table";
    begin
        Initialize(ReproKit);
        LogMgt.StartRun();
        Log(0, 'Collect started');
        CheckRoot(ReproKit);
        AddRootRecords(ReproKit);
        AddDimensionSets();
        if SmallTableLimit > 0 then
            ReadCensus();
        Log(0, 'Following relations');
        FollowRelations();
        Log(0, 'Relations followed');
        AddEntryPacks();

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
        LastUpdate := CurrentDateTime();
        Clear(PendingDetails);
        TempTableLine.Reset();
        TempTableLine.DeleteAll();
        TempKitRecord.Reset();
        TempKitRecord.DeleteAll();
        EntryPacks.Initialize(ReproKit."Include Inventory", ReproKit."Include Open Entries");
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
        Census: Record "Repro Kit Census";
        SkippedTables: List of [Integer];
    begin
        ClearCensus();
        DiagnosedTables := 0;
        if CanCommit() then
            CountInSessions()
        else
            CountInline();
        Census.SetRange("Kit Code", KitCode);
        Census.SetFilter("Table ID", '<>%1&<>%2', Database::"Dimension Set Entry", Database::"Dimension Set Tree Node");
        if Census.FindSet() then
            repeat
                if Census.Failed then begin
                    SkippedTables.Add(Census."Table ID");
                    AddSkippedLine(Census."Table ID", Census."Error Text");
                end else
                    if not Census."Can Read" then begin
                        SkippedTables.Add(Census."Table ID");
                        AddSkippedLine(Census."Table ID", NoReadPermissionTxt);
                    end else
                        TakeTable(Census."Table ID", Census.Records, Census."Is Entry Table");
            until Census.Next() = 0;
        Reader.SetSkippedTables(SkippedTables);
        ClearCensus();
        Log(0, 'Census finished');
    end;

    local procedure ClearCensus()
    var
        Census: Record "Repro Kit Census";
        Chunk: Record "Repro Kit Census Chunk";
    begin
        Census.SetRange("Kit Code", KitCode);
        Census.DeleteAll();
        Chunk.SetRange("Kit Code", KitCode);
        Chunk.DeleteAll();
        if CanCommit() then
            Commit();
    end;

    local procedure CanCommit(): Boolean
    begin
        exit(not Inline);
    end;

    local procedure ShowProgress(): Boolean
    begin
        exit(GuiAllowed() and not Inline);
    end;

    // A session cannot see uncommitted data, so without a user interface (tests, jobs) the tables are counted in this session.
    local procedure CountInline()
    var
        TableMetadata: Record "Table Metadata";
        CensusWorker: Codeunit "Repro Kit Census Worker";
    begin
        CensusWorker.FilterTables(TableMetadata);
        if TableMetadata.FindSet() then
            repeat
                CensusWorker.StoreCount(KitCode, TableMetadata.ID, SmallTableLimit);
            until TableMetadata.Next() = 0;
    end;

    // The tables are counted in short sessions of their own, so no single session has to read all of them.
    local procedure CountInSessions()
    var
        TableMetadata: Record "Table Metadata";
        CensusWorker: Codeunit "Repro Kit Census Worker";
        TableIds: List of [Integer];
        FirstIndex: Integer;
        LastIndex: Integer;
    begin
        CensusWorker.FilterTables(TableMetadata);
        if TableMetadata.FindSet() then
            repeat
                TableIds.Add(TableMetadata.ID);
            until TableMetadata.Next() = 0;
        Window.Open(ProgressTxt);
        Window.Update(1, 0);
        Window.Update(2, TableIds.Count());
        FirstIndex := 1;
        while FirstIndex <= TableIds.Count() do begin
            LastIndex := FirstIndex + 199;
            if LastIndex > TableIds.Count() then
                LastIndex := TableIds.Count();
            RunChunk(TableIds.Get(FirstIndex), TableIds.Get(LastIndex));
            FirstIndex := LastIndex + 1;
        end;
        Window.Close();
    end;

    local procedure RunChunk(FromTableId: Integer; ToTableId: Integer)
    var
        Chunk: Record "Repro Kit Census Chunk";
        Census: Record "Repro Kit Census";
        SessionId: Integer;
        Restarts: Integer;
    begin
        while FromTableId <= ToTableId do begin
            Clear(Chunk);
            Chunk."Kit Code" := KitCode;
            Chunk."From Table ID" := FromTableId;
            Chunk."To Table ID" := ToTableId;
            Chunk."Small Table Limit" := SmallTableLimit;
            Chunk.Insert();
            Commit();
            if not StartSession(SessionId, Codeunit::"Repro Kit Census Worker", CompanyName(), Chunk) then
                Error(SessionErr);
            WaitForChunk(Chunk."Entry No.", SessionId);
            Chunk.Get(Chunk."Entry No.");
            if Chunk.Finished then
                exit;
            // The session ended on this table: it is skipped and a new session takes the rest.
            Restarts += 1;
            if (Chunk."Current Table ID" = 0) or (Restarts > 100) then
                Error(SessionErr);
            if DiagnosedTables < 3 then begin
                DiagnosedTables += 1;
                RunDiagnose(Chunk."Current Table ID");
            end;
            if not Census.Get(KitCode, Chunk."Current Table ID") then begin
                Census.Init();
                Census."Kit Code" := KitCode;
                Census."Table ID" := Chunk."Current Table ID";
                Census.Failed := true;
                Census."Error Text" := CopyStr(WorkerStoppedTxt, 1, MaxStrLen(Census."Error Text"));
                Census.Insert();
                Commit();
            end;
            FromTableId := Chunk."Current Table ID" + 1;
        end;
    end;

    // Counts the table once more and logs every step, so that the log shows what stops the session.
    local procedure RunDiagnose(TableID: Integer)
    var
        Chunk: Record "Repro Kit Census Chunk";
        SessionId: Integer;
    begin
        Log(TableID, 'diagnose started');
        Clear(Chunk);
        Chunk."Kit Code" := KitCode;
        Chunk."From Table ID" := TableID;
        Chunk."To Table ID" := TableID;
        Chunk."Small Table Limit" := SmallTableLimit;
        Chunk.Diagnose := true;
        Chunk.Insert();
        Commit();
        if StartSession(SessionId, Codeunit::"Repro Kit Census Worker", CompanyName(), Chunk) then
            WaitForChunk(Chunk."Entry No.", SessionId);
    end;

    local procedure WaitForChunk(ChunkEntryNo: Integer; SessionId: Integer)
    var
        Chunk: Record "Repro Kit Census Chunk";
        Census: Record "Repro Kit Census";
        Started: DateTime;
        LastLoggedTableId: Integer;
    begin
        Started := CurrentDateTime();
        Census.SetRange("Kit Code", KitCode);
        repeat
            Sleep(300);
            Commit();
            Chunk.Get(ChunkEntryNo);
            if Chunk.Finished then
                exit;
            if Chunk."Current Table ID" <> LastLoggedTableId then begin
                LastLoggedTableId := Chunk."Current Table ID";
                Log(LastLoggedTableId, 'counting');
            end;
            Window.Update(1, Census.Count());
            Window.Update(3, Chunk."Current Table ID");
            if CurrentDateTime() - Started > 600000 then begin
                StopSession(SessionId);
                exit;
            end;
        until not IsSessionActive(SessionId);
    end;
    local procedure Log(TableID: Integer; Description: Text)
    begin
        LogMgt.Log(TableID, Description);
    end;

    local procedure TakeTable(TableID: Integer; Records: Integer; IsEntryTable: Boolean)
    begin
        if Records = 0 then
            exit;
        if IsEntryTable or IsExcludedTable(TableID) or (TableID = RootTableID) or (Records > SmallTableLimit) then
            exit;
        if RecordCount + Records > KitLimit then begin
            MarkTruncated(TableID);
            exit;
        end;
        Log(TableID, StrSubstNo('Take all %1 records', Records));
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
        if ShowProgress() then begin
            Window.Open(FollowingTxt);
            Window.Update(1, 0);
            Window.Update(2, RecordCount);
            LastUpdate := CurrentDateTime();
        end;
        repeat
            ProcessWorkList();
        until not ResolvePending();
        if ShowProgress() then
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
        if not ShowProgress() or (CurrentDateTime() - LastUpdate < 300) then
            exit;
        Window.Update(1, ProcessedRecords);
        Window.Update(2, RecordCount);
        LastUpdate := CurrentDateTime();
    end;

    local procedure ProcessRecord(TableID: Integer; SystemId: Guid)
    var
        SourceRef: RecordRef;
    begin
        Log(TableID, 'process record');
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
            if IsTakenCompletely(TargetRef.Number()) then begin
                EntryPacks.NoteUsedRecord(TargetRef);
                continue;
            end;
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
    begin
        // AL does not short-circuit: the key lookup would open a skipped table.
        if IsTakenCompletely(ChildTableID) then begin
            NoteRecordsUsedByDetails(ParentRef, ChildTableID, ChildFieldNo, ParentFieldNo);
            exit;
        end;
        if FindChildren(ParentRef, ChildRef, ChildTableID, ChildFieldNo, ParentFieldNo) then
            TakeChildren(ParentRef.Number(), ChildRef, ChildFieldNo);
    end;

    local procedure FindChildren(ParentRef: RecordRef; var ChildRef: RecordRef; ChildTableID: Integer; ChildFieldNo: Integer; ParentFieldNo: Integer): Boolean
    var
        Indexed: Boolean;
    begin
        if not Reader.IsPrimaryKeyField(ChildTableID, ChildFieldNo) then
            exit(false);
        if Reader.IsBlank(ParentRef.Field(ParentFieldNo)) then
            exit(false);
        Log(ChildTableID, 'child open');
        ChildRef.Open(ChildTableID);
        if not TryFilterChildren(ParentRef, ChildRef, ChildFieldNo, ParentFieldNo, Indexed) then
            exit(false);
        if not Indexed then begin
            Log(ChildTableID, 'child skipped, no key');
            exit(false);
        end;
        exit(ChildRef.FindSet());
    end;

    // The lines of a document can sit in a small table. They are in the kit anyway, but the items they use
    // have to be known, because an entry pack only takes the entries of records the kit uses.
    local procedure NoteRecordsUsedByDetails(ParentRef: RecordRef; ChildTableID: Integer; ChildFieldNo: Integer; ParentFieldNo: Integer)
    var
        ChildRef: RecordRef;
        Examined: Integer;
    begin
        if not EntryPacks.IsActive() then
            exit;
        if not IsSmallTable(ChildTableID) then
            exit;
        if not FindChildren(ParentRef, ChildRef, ChildTableID, ChildFieldNo, ParentFieldNo) then
            exit;
        repeat
            Examined += 1;
            if Examined > RelationStepLimit then begin
                NoteDetailsNotChecked(ChildTableID);
                exit;
            end;
            if IsChildOf(ChildRef, ChildFieldNo, ParentRef.Number()) then
                NoteReferencedRecords(ChildRef);
        until ChildRef.Next() = 0;
    end;

    local procedure IsChildOf(ChildRef: RecordRef; ChildFieldNo: Integer; ParentTableID: Integer): Boolean
    var
        RelatedTableID: Integer;
        RelatedFieldNo: Integer;
    begin
        if not Reader.GetActiveRelation(ChildRef, ChildFieldNo, RelatedTableID, RelatedFieldNo) then
            exit(false);
        exit(RelatedTableID = ParentTableID);
    end;

    local procedure NoteDetailsNotChecked(TableID: Integer)
    begin
        if not TempTableLine.Get(KitCode, TableID) then
            exit;
        TempTableLine.Truncated := true;
        if TempTableLine."Skip Reason" = '' then
            TempTableLine."Skip Reason" := CopyStr(StrSubstNo(DetailsNotCheckedTxt, RelationStepLimit), 1, MaxStrLen(TempTableLine."Skip Reason"));
        TempTableLine.Modify(false);
    end;

    // Only a record of an anchor table can get entries, so the others are not read.
    local procedure NoteReferencedRecords(SourceRef: RecordRef)
    var
        TargetRef: RecordRef;
        FieldNos: List of [Integer];
        FieldNo: Integer;
    begin
        Reader.GetReferenceFields(SourceRef.Number(), FieldNos);
        foreach FieldNo in FieldNos do
            if PointsToAnchorTable(SourceRef, FieldNo) then
                if Reader.FindRelatedRecord(SourceRef, FieldNo, TargetRef) then
                    EntryPacks.NoteUsedRecord(TargetRef);
    end;

    local procedure PointsToAnchorTable(SourceRef: RecordRef; FieldNo: Integer): Boolean
    var
        RelatedTableID: Integer;
        RelatedFieldNo: Integer;
    begin
        if not Reader.GetActiveRelation(SourceRef, FieldNo, RelatedTableID, RelatedFieldNo) then
            exit(false);
        exit(EntryPacks.IsAnchorTable(RelatedTableID));
    end;

    local procedure AddEntryPacks()
    var
        TempPackRecord: Record "Repro Kit Record" temporary;
        TempPackLine: Record "Repro Kit Table" temporary;
    begin
        if not EntryPacks.IsActive() then
            exit;
        Log(0, 'Adding entry packs');
        EntryPacks.Collect(TempKitRecord, KitLimit - RecordCount, TempPackRecord, TempPackLine);
        if TempPackRecord.FindSet() then
            repeat
                AddRecordById(TempPackRecord."Table ID", TempPackRecord."Record System Id", "Repro Kit Reason"::"Entry Pack", true);
            until TempPackRecord.Next() = 0;
        if TempPackLine.FindSet() then
            repeat
                ApplyPackLine(TempPackLine);
            until TempPackLine.Next() = 0;
        Log(0, 'Entry packs added');
    end;

    local procedure ApplyPackLine(TempPackLine: Record "Repro Kit Table" temporary)
    begin
        if TempPackLine.Reason = TempPackLine.Reason::Skipped then begin
            if not TempTableLine.Get(KitCode, TempPackLine."Table ID") then
                AddSkippedLine(TempPackLine."Table ID", NoReadPermissionTxt);
            exit;
        end;
        GetLine(TempPackLine."Table ID", "Repro Kit Reason"::"Entry Pack");
        if TempPackLine.Truncated then
            TempTableLine.Truncated := true;
        if TempTableLine."Skip Reason" = '' then
            TempTableLine."Skip Reason" := TempPackLine."Skip Reason";
        TempTableLine.Modify(false);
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
        Log(ParentRef.Number(), 'default dimensions');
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
    begin
        exit(AddRecordById(RecRef.Number(), RecRef.Field(RecRef.SystemIdNo()).Value(), Reason, Processed));
    end;

    local procedure AddRecordById(TableID: Integer; SystemId: Guid; Reason: Enum "Repro Kit Reason"; Processed: Boolean): Boolean
    begin
        if TempKitRecord.Get(TableID, SystemId) then
            exit(false);
        TempKitRecord.Init();
        TempKitRecord."Table ID" := TableID;
        TempKitRecord."Record System Id" := SystemId;
        TempKitRecord.Reason := Reason;
        TempKitRecord.Processed := Processed;
        TempKitRecord.Insert();
        RecordCount += 1;
        GetLine(TableID, Reason);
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

    local procedure IsSmallTable(TableID: Integer): Boolean
    begin
        if not TempTableLine.Get(KitCode, TableID) then
            exit(false);
        exit(TempTableLine.Reason = "Repro Kit Reason"::"Small Table");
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
    local procedure TryFilterChildren(ParentRef: RecordRef; var ChildRef: RecordRef; ChildFieldNo: Integer; ParentFieldNo: Integer; var Indexed: Boolean)
    begin
        ChildRef.Field(ChildFieldNo).SetRange(ParentRef.Field(ParentFieldNo).Value());
        Reader.ApplySamePrimaryKeyFilters(ParentRef, ChildRef, ChildFieldNo);
        Indexed := Reader.SelectFilteredKey(ChildRef);
    end;
}
