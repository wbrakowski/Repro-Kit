namespace ReproKit;

using System.Apps;
using System.Environment;
using System.IO;
using System.Reflection;
using System.Utilities;

codeunit 98518 "Repro Kit Exporter"
{
    var
        Converter: Codeunit "Repro Kit Value Converter";
        Classifier: Codeunit "Repro Kit Field Classifier";
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        KeptFieldCount: Integer;
        Anonymize: Boolean;
        FormatVersionTok: Label '1', Locked = true;
        ManifestFileTok: Label 'manifest.json', Locked = true;
        FileExtensionTok: Label '.reprokit', Locked = true;

    procedure Export(var ReproKit: Record "Repro Kit")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        BuildKit(ReproKit, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := ReproKit.Code + FileExtensionTok;
        DownloadFromStream(InStr, '', '', '', FileName);
    end;

    // Collects again because the work list of the collector is never stored.
    procedure BuildKit(var ReproKit: Record "Repro Kit"; var TempBlob: Codeunit "Temp Blob")
    var
        Collector: Codeunit "Repro Kit Collector";
        DataCompression: Codeunit "Data Compression";
        TempKitRecord: Record "Repro Kit Record" temporary;
        TablesJson: JsonArray;
        OutStr: OutStream;
    begin
        Collector.Collect(ReproKit);
        Collector.GetRecords(TempKitRecord);
        Anonymize := ReproKit."Anonymize on Export";
        Anonymizer.StartRun();
        KeptFieldCount := 0;

        DataCompression.CreateZipArchive();
        AddTables(ReproKit.Code, TempKitRecord, DataCompression, TablesJson);
        AddTextEntry(DataCompression, ManifestFileTok, GetManifest(ReproKit, TablesJson));
        TempBlob.CreateOutStream(OutStr);
        DataCompression.SaveZipArchive(OutStr);
        DataCompression.CloseZipArchive();
    end;

    // Personal fields of the last anonymized file that a keep rule left with their real values.
    procedure GetKeptFieldCount(): Integer
    begin
        exit(KeptFieldCount);
    end;

    local procedure AddTables(KitCode: Code[20]; var TempKitRecord: Record "Repro Kit Record" temporary; var DataCompression: Codeunit "Data Compression"; var TablesJson: JsonArray)
    var
        KitRecords: Record "Repro Kit Record" temporary;
        TableID: Integer;
    begin
        repeat
            TempKitRecord.Reset();
            TempKitRecord.SetFilter("Table ID", '>%1', TableID);
            if not TempKitRecord.FindFirst() then
                exit;
            TableID := TempKitRecord."Table ID";
            KitRecords.Copy(TempKitRecord, true);
            KitRecords.SetRange("Table ID", TableID);
            AddTable(KitCode, TableID, KitRecords, DataCompression, TablesJson);
        until false;
    end;

    local procedure AddTable(KitCode: Code[20]; TableID: Integer; var KitRecords: Record "Repro Kit Record" temporary; var DataCompression: Codeunit "Data Compression"; var TablesJson: JsonArray)
    var
        ReproKitTable: Record "Repro Kit Table";
        RecRef: RecordRef;
        FieldNos: List of [Integer];
        KeptFields: List of [Integer];
        ReplacedFields: Dictionary of [Integer, Integer];
        RecordsJson: JsonArray;
        TableJson: JsonObject;
        RecordsText: Text;
        FileName: Text;
    begin
        GetExportFields(TableID, FieldNos);
        if Anonymize then
            Classifier.GetReplacedFields(TableID, ReplacedFields, KeptFields);
        KeptFieldCount += KeptFields.Count();
        RecRef.Open(TableID);
        if KitRecords.FindSet() then
            repeat
                if RecRef.GetBySystemId(KitRecords."Record System Id") then
                    RecordsJson.Add(GetRecordJson(RecRef, FieldNos, ReplacedFields));
            until KitRecords.Next() = 0;

        FileName := StrSubstNo('tables/%1.json', TableID);
        RecordsJson.WriteTo(RecordsText);
        AddTextEntry(DataCompression, FileName, RecordsText);

        TableJson.Add('id', TableID);
        TableJson.Add('name', RecRef.Name());
        TableJson.Add('records', RecordsJson.Count());
        if ReproKitTable.Get(KitCode, TableID) then begin
            TableJson.Add('reason', Format(ReproKitTable.Reason, 0, 9));
            TableJson.Add('truncated', ReproKitTable.Truncated);
        end;
        TableJson.Add('file', FileName);
        TableJson.Add('fields', GetFieldsJson(TableID, FieldNos));
        TableJson.Add('notExportedFields', GetNotExportedFieldsJson(TableID));
        if Anonymize then begin
            TableJson.Add('anonymizedFields', GetFieldNosJson(ReplacedFields.Keys()));
            TableJson.Add('keptFields', GetFieldNosJson(KeptFields));
        end;
        TablesJson.Add(TableJson);
    end;

    local procedure GetRecordJson(RecRef: RecordRef; FieldNos: List of [Integer]; ReplacedFields: Dictionary of [Integer, Integer]): JsonObject
    var
        RecordJson: JsonObject;
        FieldNo: Integer;
    begin
        foreach FieldNo in FieldNos do
            RecordJson.Add(Format(FieldNo), GetValueText(RecRef.Field(FieldNo), ReplacedFields));
        RecordJson.Add(Format(RecRef.SystemIdNo()), Converter.ToText(RecRef.Field(RecRef.SystemIdNo())));
        exit(RecordJson);
    end;

    // The real value of a replaced field never reaches the file. A replaced BLOB is not even read.
    local procedure GetValueText(FieldRef: FieldRef; ReplacedFields: Dictionary of [Integer, Integer]): Text
    var
        Category: Enum "Repro Kit Field Category";
        CategoryNo: Integer;
    begin
        if not ReplacedFields.Get(FieldRef.Number(), CategoryNo) then
            exit(Converter.ToText(FieldRef));
        Category := "Repro Kit Field Category".FromInteger(CategoryNo);
        if Category = Category::Blob then
            exit('');
        exit(Anonymizer.Replace(Converter.ToText(FieldRef), Category, FieldRef.Length()));
    end;

    local procedure GetFieldNosJson(FieldNos: List of [Integer]): JsonArray
    var
        FieldsJson: JsonArray;
        FieldNo: Integer;
    begin
        foreach FieldNo in FieldNos do
            FieldsJson.Add(FieldNo);
        exit(FieldsJson);
    end;

    local procedure GetFieldsJson(TableID: Integer; FieldNos: List of [Integer]): JsonArray
    var
        Field: Record Field;
        FieldsJson: JsonArray;
        FieldJson: JsonObject;
        FieldNo: Integer;
    begin
        foreach FieldNo in FieldNos do begin
            Field.Get(TableID, FieldNo);
            Clear(FieldJson);
            FieldJson.Add('no', FieldNo);
            FieldJson.Add('name', Field.FieldName);
            FieldJson.Add('type', Format(Field.Type, 0, 9));
            FieldsJson.Add(FieldJson);
        end;
        exit(FieldsJson);
    end;

    local procedure GetNotExportedFieldsJson(TableID: Integer): JsonArray
    var
        Field: Record Field;
        FieldsJson: JsonArray;
    begin
        Field.SetRange(TableNo, TableID);
        Field.SetFilter("No.", '<%1', 2000000000);
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetRange(Enabled, true);
        Field.SetFilter(Type, '%1|%2|%3', Field.Type::Media, Field.Type::MediaSet, Field.Type::RecordID);
        if Field.FindSet() then
            repeat
                FieldsJson.Add(Field."No.");
            until Field.Next() = 0;
        exit(FieldsJson);
    end;

    local procedure GetExportFields(TableID: Integer; var FieldNos: List of [Integer])
    var
        Field: Record Field;
    begin
        Clear(FieldNos);
        Field.SetRange(TableNo, TableID);
        Field.SetFilter("No.", '<%1', 2000000000);
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetRange(Enabled, true);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        Field.SetFilter(Type, '<>%1&<>%2&<>%3', Field.Type::Media, Field.Type::MediaSet, Field.Type::RecordID);
        if Field.FindSet() then
            repeat
                FieldNos.Add(Field."No.");
            until Field.Next() = 0;
    end;

    local procedure GetManifest(ReproKit: Record "Repro Kit"; TablesJson: JsonArray): Text
    var
        SystemConstants: Codeunit "Application System Constants";
        ManifestJson: JsonObject;
        ApplicationVersion: Text;
        ManifestText: Text;
    begin
        ApplicationVersion := SystemConstants.ApplicationVersion();
        ManifestJson.Add('formatVersion', FormatVersionTok);
        ManifestJson.Add('kitCode', ReproKit.Code);
        ManifestJson.Add('description', GetFreeText(ReproKit.Description));
        ManifestJson.Add('createdAt', Format(CurrentDateTime(), 0, 9));
        ManifestJson.Add('anonymized', Anonymize);
        if not Anonymize then
            ManifestJson.Add('createdBy', UserId());
        ManifestJson.Add('sourceCompany', GetSourceCompany());
        ManifestJson.Add('applicationVersion', ApplicationVersion);
        ManifestJson.Add('country', SelectStr(1, ConvertStr(ApplicationVersion, ' ', ',')));
        ManifestJson.Add('rootTableId', ReproKit."Root Table ID");
        ManifestJson.Add('rootFilter', GetFreeText(ReproKit."Root Filter"));
        ManifestJson.Add('entryPacks', GetEntryPacksJson(ReproKit));
        ManifestJson.Add('apps', GetAppsJson());
        ManifestJson.Add('tables', TablesJson);
        ManifestJson.WriteTo(ManifestText);
        exit(ManifestText);
    end;

    // Text the user typed can name a person or a customer, so an anonymized file leaves it out.
    local procedure GetFreeText(Value: Text): Text
    begin
        if Anonymize then
            exit('');
        exit(Value);
    end;

    // The name of a company often is the name of the customer. It gets the replacement the same name gets in the tables.
    local procedure GetSourceCompany(): Text
    var
        ReproKit: Record "Repro Kit";
    begin
        if not Anonymize then
            exit(CompanyName());
        exit(Anonymizer.Replace(CompanyName(), "Repro Kit Field Category"::Name, MaxStrLen(ReproKit."Source Company Name")));
    end;

    local procedure GetEntryPacksJson(ReproKit: Record "Repro Kit"): JsonObject
    var
        PacksJson: JsonObject;
    begin
        PacksJson.Add('inventory', ReproKit."Include Inventory");
        PacksJson.Add('openEntries', ReproKit."Include Open Entries");
        exit(PacksJson);
    end;

    local procedure GetAppsJson(): JsonArray
    var
        InstalledApp: Record "NAV App Installed App";
        AppsJson: JsonArray;
        AppJson: JsonObject;
    begin
        if InstalledApp.FindSet() then
            repeat
                Clear(AppJson);
                AppJson.Add('id', Format(InstalledApp."App ID", 0, 9));
                AppJson.Add('name', InstalledApp.Name);
                AppJson.Add('publisher', InstalledApp.Publisher);
                AppJson.Add('version', StrSubstNo('%1.%2.%3.%4', InstalledApp."Version Major", InstalledApp."Version Minor", InstalledApp."Version Build", InstalledApp."Version Revision"));
                AppsJson.Add(AppJson);
            until InstalledApp.Next() = 0;
        exit(AppsJson);
    end;

    local procedure AddTextEntry(var DataCompression: Codeunit "Data Compression"; EntryName: Text; Content: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(Content);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        DataCompression.AddEntry(InStr, EntryName);
    end;
}
