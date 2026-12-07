namespace ReproKit;

using System.IO;
using System.Utilities;

codeunit 98523 "Repro Kit Importer"
{
    var
        DataCompression: Codeunit "Data Compression";
        Compatibility: Codeunit "Repro Kit Compatibility";
        Json: Codeunit "Repro Kit Json";
        Manifest: JsonObject;
        Entries: List of [Text];
        IsOpen: Boolean;
        ManifestFileTok: Label 'manifest.json', Locked = true;
        FormatVersionTok: Label '1', Locked = true;
        NotAKitFileErr: Label 'The file is not a kit file.';
        NoManifestErr: Label 'The kit file has no manifest.';
        UnreadableManifestErr: Label 'The manifest of the kit file cannot be read.';
        UnknownFormatErr: Label 'The kit file has the format version %1. This app reads version %2.', Comment = '%1=version in the file, %2=version this app reads';
        NotOpenErr: Label 'Open a kit file first.';
        BlockedErr: Label 'The kit cannot be imported. Resolve the blocking findings first.';
        TableMissingTxt: Label 'The table does not exist here.';
        FieldsSkippedTxt: Label '%1 fields do not exist here or have another type and were skipped.', Comment = '%1=number of fields';
        ImportingTxt: Label 'Importing the records into the new company...\Tables done: #1#####\Tables in the file: #3#####\Current table: #2##############################', Locked = true;

    procedure Open(var InStr: InStream)
    var
        ManifestText: Text;
        FileVersion: Text;
    begin
        Close();
        if not TryOpenZip(InStr) then
            Error(NotAKitFileErr);
        IsOpen := true;
        DataCompression.GetEntryList(Entries);
        if not Entries.Contains(ManifestFileTok) then begin
            Close();
            Error(NoManifestErr);
        end;
        ManifestText := ReadEntry(ManifestFileTok);
        if not Manifest.ReadFrom(ManifestText) then begin
            Close();
            Error(UnreadableManifestErr);
        end;
        FileVersion := Json.GetText(Manifest, 'formatVersion');
        if FileVersion <> FormatVersionTok then begin
            Close();
            Error(UnknownFormatErr, FileVersion, FormatVersionTok);
        end;
    end;

    procedure Close()
    begin
        if IsOpen then
            DataCompression.CloseZipArchive();
        IsOpen := false;
        Clear(Manifest);
        Clear(Entries);
    end;

    procedure GetManifest(): JsonObject
    begin
        TestOpen();
        exit(Manifest);
    end;

    procedure Check(var CheckLines: Record "Repro Kit Check Line" temporary)
    begin
        TestOpen();
        Compatibility.Check(Manifest, CheckLines);
    end;

    procedure Import(var ReproKit: Record "Repro Kit")
    var
        CheckLines: Record "Repro Kit Check Line" temporary;
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";
    begin
        TestOpen();
        Compatibility.Check(Manifest, CheckLines);
        if Compatibility.HasBlockingLines(CheckLines) then
            Error(BlockedErr);
        CreateRegisterEntry(ReproKit);
        ReproCompanyMgt.CreateCompany(ReproKit);
        ImportTables(ReproKit);
        ReproKit.Status := ReproKit.Status::"Company Created";
        ReproKit.Modify(false);
        Commit();
    end;

    [TryFunction]
    local procedure TryOpenZip(var InStr: InStream)
    begin
        DataCompression.OpenZipArchive(InStr, false);
    end;

    local procedure TestOpen()
    begin
        if not IsOpen then
            Error(NotOpenErr);
    end;

    local procedure CreateRegisterEntry(var ReproKit: Record "Repro Kit")
    var
        KitCode: Code[20];
    begin
        KitCode := CopyStr(Json.GetText(Manifest, 'kitCode'), 1, MaxStrLen(KitCode));
        if ReproKit.Get(KitCode) then
            ReproKit.Delete(true);
        ReproKit.Init();
        ReproKit.Code := KitCode;
        ReproKit.Description := CopyStr(Json.GetText(Manifest, 'description'), 1, MaxStrLen(ReproKit.Description));
        ReproKit.Validate("Root Table ID", Json.GetInteger(Manifest, 'rootTableId'));
        ReproKit."Root Filter" := CopyStr(Json.GetText(Manifest, 'rootFilter'), 1, MaxStrLen(ReproKit."Root Filter"));
        ReproKit.Insert(true);
        ReproKit."Source Company Name" := CopyStr(Json.GetText(Manifest, 'sourceCompany'), 1, MaxStrLen(ReproKit."Source Company Name"));
        ReproKit."Source Environment" := CopyStr(Json.GetText(Manifest, 'applicationVersion'), 1, MaxStrLen(ReproKit."Source Environment"));
        ReproKit.Origin := ReproKit.Origin::Imported;
        ReproKit.Anonymized := Json.GetBoolean(Manifest, 'anonymized');
        SetEntryPacks(ReproKit);
        ReproKit.Status := ReproKit.Status::Collected;
        ReproKit.Modify(false);
    end;

    local procedure SetEntryPacks(var ReproKit: Record "Repro Kit")
    var
        PacksToken: JsonToken;
    begin
        if not Manifest.Get('entryPacks', PacksToken) then
            exit;
        if not PacksToken.IsObject() then
            exit;
        ReproKit."Include Inventory" := Json.GetBoolean(PacksToken.AsObject(), 'inventory');
        ReproKit."Include Open Entries" := Json.GetBoolean(PacksToken.AsObject(), 'openEntries');
    end;

    local procedure ImportTables(var ReproKit: Record "Repro Kit")
    var
        TableToken: JsonToken;
        TablesJson: JsonArray;
        Window: Dialog;
        TablesTotal: Integer;
        TablesDone: Integer;
        CurrentTable: Text;
        RecordsTotal: Integer;
    begin
        TablesJson := Json.GetArray(Manifest, 'tables');
        TablesTotal := TablesJson.Count();
        if GuiAllowed() then
            Window.Open(ImportingTxt, TablesDone, CurrentTable, TablesTotal);
        foreach TableToken in TablesJson do begin
            CurrentTable := Json.GetText(TableToken.AsObject(), 'name');
            if GuiAllowed() then begin
                Window.Update(1, TablesDone);
                Window.Update(2, CurrentTable);
            end;
            RecordsTotal += ImportTable(ReproKit, TableToken.AsObject());
            TablesDone += 1;
        end;
        if GuiAllowed() then
            Window.Close();
        ReproKit."No. of Tables" := TablesTotal;
        ReproKit."No. of Records" := RecordsTotal;
        ReproKit.Modify(false);
    end;

    local procedure ImportTable(ReproKit: Record "Repro Kit"; TableJson: JsonObject): Integer
    var
        ReproKitTable: Record "Repro Kit Table";
        FieldNos: List of [Integer];
        RecordsJson: JsonArray;
        TableID: Integer;
        Inserted: Integer;
        SkippedFields: Integer;
        FirstError: Text;
    begin
        TableID := Json.GetInteger(TableJson, 'id');
        ReproKitTable.Init();
        ReproKitTable."Kit Code" := ReproKit.Code;
        ReproKitTable."Table ID" := TableID;
        ReproKitTable."Table Caption" := CopyStr(Json.GetText(TableJson, 'name'), 1, MaxStrLen(ReproKitTable."Table Caption"));
        ReproKitTable."No. of Records" := Json.GetInteger(TableJson, 'records');
        ReproKitTable.Truncated := Json.GetBoolean(TableJson, 'truncated');
        if not Evaluate(ReproKitTable.Reason, Json.GetText(TableJson, 'reason'), 9) then
            ReproKitTable.Reason := ReproKitTable.Reason::Detail;

        if not Compatibility.IsTableImportable(TableID) then begin
            ReproKitTable.Reason := ReproKitTable.Reason::Skipped;
            ReproKitTable."Skip Reason" := TableMissingTxt;
            ReproKitTable.Insert(false);
            exit(0);
        end;

        GetImportFields(TableID, TableJson, FieldNos, SkippedFields);
        if SkippedFields > 0 then
            ReproKitTable."Skip Reason" := CopyStr(StrSubstNo(FieldsSkippedTxt, SkippedFields), 1, MaxStrLen(ReproKitTable."Skip Reason"));
        RecordsJson := ReadRecords(Json.GetText(TableJson, 'file'));
        Inserted := WriteTable(TableID, ReproKit."Company Name", RecordsJson, FieldNos, FirstError);
        ReproKitTable."No. of Copied Records" := Inserted;
        ReproKitTable."No. of Failed Records" := RecordsJson.Count() - Inserted;
        if FirstError <> '' then
            ReproKitTable."Skip Reason" := CopyStr(FirstError, 1, MaxStrLen(ReproKitTable."Skip Reason"));
        ReproKitTable.Insert(false);
        exit(Inserted);
    end;

    local procedure GetImportFields(TableID: Integer; TableJson: JsonObject; var FieldNos: List of [Integer]; var SkippedFields: Integer)
    var
        FieldToken: JsonToken;
        FieldNo: Integer;
    begin
        Clear(FieldNos);
        SkippedFields := 0;
        foreach FieldToken in Json.GetArray(TableJson, 'fields') do begin
            FieldNo := Json.GetInteger(FieldToken.AsObject(), 'no');
            if Compatibility.IsFieldImportable(TableID, FieldNo, Json.GetText(FieldToken.AsObject(), 'type')) then
                FieldNos.Add(FieldNo)
            else
                SkippedFields += 1;
        end;
    end;

    local procedure ReadRecords(FileName: Text): JsonArray
    var
        RecordsJson: JsonArray;
    begin
        if not Entries.Contains(FileName) then
            exit(RecordsJson);
        RecordsJson.ReadFrom(ReadEntry(FileName));
        exit(RecordsJson);
    end;

    // One failing record must not take the rest of the table with it, so a failed table is retried record by record.
    local procedure WriteTable(TableID: Integer; TargetCompanyName: Text[30]; RecordsJson: JsonArray; FieldNos: List of [Integer]; var FirstError: Text) Inserted: Integer
    var
        Writer: Codeunit "Repro Kit Import Writer";
        SingleRecord: JsonArray;
        RecordToken: JsonToken;
    begin
        Commit();
        Writer.SetData(TableID, TargetCompanyName, RecordsJson, FieldNos);
        if Writer.Run() then
            exit(Writer.GetInserted());

        foreach RecordToken in RecordsJson do begin
            Clear(SingleRecord);
            SingleRecord.Add(RecordToken);
            Commit();
            Clear(Writer);
            Writer.SetData(TableID, TargetCompanyName, SingleRecord, FieldNos);
            if Writer.Run() then
                Inserted += Writer.GetInserted()
            else
                if FirstError = '' then
                    FirstError := GetLastErrorText();
        end;
    end;

    local procedure ReadEntry(EntryName: Text): Text
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        Content: Text;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        DataCompression.ExtractEntry(EntryName, OutStr);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.ReadText(Content);
        exit(Content);
    end;
}
