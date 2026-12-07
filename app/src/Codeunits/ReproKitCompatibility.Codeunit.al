namespace ReproKit;

using System.Apps;
using System.Environment;
using System.Reflection;

codeunit 98522 "Repro Kit Compatibility"
{
    var
        Json: Codeunit "Repro Kit Json";
        BaseApplicationIdTok: Label '437dbf0e-84ff-417a-965d-ed2bb9650972', Locked = true;
        MicrosoftTok: Label 'Microsoft', Locked = true;
        NoKitCodeErr: Label 'The file has no kit code.';
        NotAnonymizedMsg: Label 'The file is not anonymized. It can contain real names, addresses, e-mail addresses, phone numbers, bank data, identity numbers and user names.';
        KeptFieldsMsg: Label 'The file is anonymized, but %1 fields of the table %2 %3 keep their real values because of a keep rule: %4', Comment = '%1=number of fields, %2=table id, %3=table name, %4=field names';
        CannotCreateErr: Label 'The company cannot be created: %1', Comment = '%1=reason';
        KitHasCompanyErr: Label 'The kit %1 already has the company %2.', Comment = '%1=kit code, %2=company name';
        KitIsReplacedMsg: Label 'The kit %1 exists in the register without a company. Its register entry is replaced.', Comment = '%1=kit code';
        MajorVersionMsg: Label 'The file comes from version %1 of Business Central, this environment runs version %2. Tables and fields that differ are skipped.', Comment = '%1=major version of the file, %2=major version here';
        CountryMsg: Label 'The file comes from country version %1, this environment is %2.', Comment = '%1=country of the file, %2=country here';
        AppMissingMsg: Label 'The app %1 by %2 is not installed here. Its tables and fields are skipped.', Comment = '%1=app name, %2=publisher';
        AppVersionMsg: Label 'The app %1 has version %2 in the file and version %3 here.', Comment = '%1=app name, %2=version in the file, %3=version here';
        TableMissingMsg: Label 'The table %1 %2 does not exist here. Its %3 records are skipped.', Comment = '%1=table id, %2=table name, %3=number of records';
        FieldsMissingMsg: Label '%1 fields of the table %2 %3 do not exist here or have another type. They are skipped.', Comment = '%1=number of fields, %2=table id, %3=table name';

    procedure Check(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    begin
        CheckLines.Reset();
        CheckLines.DeleteAll();
        CheckKit(Manifest, CheckLines);
        CheckAnonymized(Manifest, CheckLines);
        CheckVersion(Manifest, CheckLines);
        CheckCountry(Manifest, CheckLines);
        CheckApps(Manifest, CheckLines);
        CheckTables(Manifest, CheckLines);
    end;

    procedure HasBlockingLines(var CheckLines: Record "Repro Kit Check Line" temporary): Boolean
    var
        HasLines: Boolean;
    begin
        CheckLines.SetRange(Severity, CheckLines.Severity::Blocking);
        HasLines := not CheckLines.IsEmpty();
        CheckLines.SetRange(Severity);
        exit(HasLines);
    end;

    procedure IsTableImportable(TableID: Integer): Boolean
    var
        TableMetadata: Record "Table Metadata";
    begin
        if not TableMetadata.Get(TableID) then
            exit(false);
        if TableMetadata.ObsoleteState = TableMetadata.ObsoleteState::Removed then
            exit(false);
        if TableMetadata.TableType <> TableMetadata.TableType::Normal then
            exit(false);
        exit(TableMetadata.DataPerCompany);
    end;

    procedure IsFieldImportable(TableID: Integer; FieldNo: Integer; TypeText: Text): Boolean
    var
        Field: Record Field;
    begin
        if not Field.Get(TableID, FieldNo) then
            exit(false);
        if not Field.Enabled then
            exit(false);
        if Field.Class <> Field.Class::Normal then
            exit(false);
        if Field.ObsoleteState = Field.ObsoleteState::Removed then
            exit(false);
        exit(Format(Field.Type, 0, 9) = TypeText);
    end;

    local procedure CheckKit(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        ReproKit: Record "Repro Kit";
        NewKit: Record "Repro Kit" temporary;
        KitCode: Text;
    begin
        KitCode := Json.GetText(Manifest, 'kitCode');
        if KitCode = '' then begin
            AddLine(CheckLines, CheckLines.Severity::Blocking, NoKitCodeErr);
            exit;
        end;
        if ReproKit.Get(CopyStr(KitCode, 1, MaxStrLen(ReproKit.Code))) then begin
            if not IsNullGuid(ReproKit."Company Id") then
                AddLine(CheckLines, CheckLines.Severity::Blocking, StrSubstNo(KitHasCompanyErr, ReproKit.Code, ReproKit."Company Name"))
            else
                AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(KitIsReplacedMsg, ReproKit.Code));
        end;
        NewKit.Code := CopyStr(KitCode, 1, MaxStrLen(NewKit.Code));
        if not TryCheckCanCreate(NewKit) then
            AddLine(CheckLines, CheckLines.Severity::Blocking, StrSubstNo(CannotCreateErr, GetLastErrorText()));
    end;

    [TryFunction]
    local procedure TryCheckCanCreate(NewKit: Record "Repro Kit")
    var
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";
    begin
        ReproCompanyMgt.CheckCanCreate(NewKit);
    end;

    local procedure CheckAnonymized(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        TableToken: JsonToken;
    begin
        if not Json.GetBoolean(Manifest, 'anonymized') then begin
            AddLine(CheckLines, CheckLines.Severity::Warning, NotAnonymizedMsg);
            exit;
        end;
        foreach TableToken in Json.GetArray(Manifest, 'tables') do
            CheckKeptFields(TableToken.AsObject(), CheckLines);
    end;

    // A keep rule of the source environment leaves real values in a file that says anonymized.
    local procedure CheckKeptFields(TableJson: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        KeptFields: JsonArray;
    begin
        KeptFields := Json.GetArray(TableJson, 'keptFields');
        if KeptFields.Count() = 0 then
            exit;
        AddLine(CheckLines, CheckLines.Severity::Warning,
            StrSubstNo(KeptFieldsMsg, KeptFields.Count(), Json.GetInteger(TableJson, 'id'), Json.GetText(TableJson, 'name'), GetFieldNames(TableJson, KeptFields)));
    end;

    local procedure GetFieldNames(TableJson: JsonObject; FieldNosJson: JsonArray) Names: Text
    var
        FieldToken: JsonToken;
        FieldNos: List of [Integer];
    begin
        foreach FieldToken in FieldNosJson do
            FieldNos.Add(FieldToken.AsValue().AsInteger());
        foreach FieldToken in Json.GetArray(TableJson, 'fields') do
            if FieldNos.Contains(Json.GetInteger(FieldToken.AsObject(), 'no')) then
                Names += ', ' + Json.GetText(FieldToken.AsObject(), 'name');
        exit(DelStr(Names, 1, 2));
    end;

    local procedure CheckVersion(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        InstalledApp: Record "NAV App Installed App";
        AppToken: JsonToken;
        AppJson: JsonObject;
        BaseAppId: Guid;
    begin
        Evaluate(BaseAppId, BaseApplicationIdTok, 9);
        foreach AppToken in Json.GetArray(Manifest, 'apps') do begin
            AppJson := AppToken.AsObject();
            if DelChr(LowerCase(Json.GetText(AppJson, 'id')), '=', '{}') <> BaseApplicationIdTok then
                continue;
            InstalledApp.SetRange("App ID", BaseAppId);
            if not InstalledApp.FindFirst() then
                exit;
            if GetMajor(Json.GetText(AppJson, 'version')) <> InstalledApp."Version Major" then
                AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(MajorVersionMsg, GetMajor(Json.GetText(AppJson, 'version')), InstalledApp."Version Major"));
            exit;
        end;
    end;

    local procedure CheckCountry(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        SystemConstants: Codeunit "Application System Constants";
        FileCountry: Text;
        LocalCountry: Text;
    begin
        FileCountry := Json.GetText(Manifest, 'country');
        LocalCountry := SelectStr(1, ConvertStr(SystemConstants.ApplicationVersion(), ' ', ','));
        if (FileCountry <> '') and (FileCountry <> LocalCountry) then
            AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(CountryMsg, FileCountry, LocalCountry));
    end;

    local procedure CheckApps(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        InstalledApp: Record "NAV App Installed App";
        AppToken: JsonToken;
        AppJson: JsonObject;
        AppId: Guid;
        LocalVersion: Text;
    begin
        foreach AppToken in Json.GetArray(Manifest, 'apps') do begin
            AppJson := AppToken.AsObject();
            if Json.GetText(AppJson, 'publisher') = MicrosoftTok then
                continue;
            if not Evaluate(AppId, Json.GetText(AppJson, 'id'), 9) then
                continue;
            InstalledApp.SetRange("App ID", AppId);
            if not InstalledApp.FindFirst() then begin
                AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(AppMissingMsg, Json.GetText(AppJson, 'name'), Json.GetText(AppJson, 'publisher')));
                continue;
            end;
            LocalVersion := StrSubstNo('%1.%2.%3.%4', InstalledApp."Version Major", InstalledApp."Version Minor", InstalledApp."Version Build", InstalledApp."Version Revision");
            if LocalVersion <> Json.GetText(AppJson, 'version') then
                AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(AppVersionMsg, Json.GetText(AppJson, 'name'), Json.GetText(AppJson, 'version'), LocalVersion));
        end;
    end;

    local procedure CheckTables(Manifest: JsonObject; var CheckLines: Record "Repro Kit Check Line" temporary)
    var
        TableToken: JsonToken;
        FieldToken: JsonToken;
        TableJson: JsonObject;
        FieldJson: JsonObject;
        TableID: Integer;
        MissingFields: Integer;
    begin
        foreach TableToken in Json.GetArray(Manifest, 'tables') do begin
            TableJson := TableToken.AsObject();
            TableID := Json.GetInteger(TableJson, 'id');
            if not IsTableImportable(TableID) then begin
                AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(TableMissingMsg, TableID, Json.GetText(TableJson, 'name'), Json.GetInteger(TableJson, 'records')));
                continue;
            end;
            MissingFields := 0;
            foreach FieldToken in Json.GetArray(TableJson, 'fields') do begin
                FieldJson := FieldToken.AsObject();
                if not IsFieldImportable(TableID, Json.GetInteger(FieldJson, 'no'), Json.GetText(FieldJson, 'type')) then
                    MissingFields += 1;
            end;
            if MissingFields > 0 then
                AddLine(CheckLines, CheckLines.Severity::Warning, StrSubstNo(FieldsMissingMsg, MissingFields, TableID, Json.GetText(TableJson, 'name')));
        end;
    end;

    local procedure GetMajor(VersionText: Text): Integer
    var
        Major: Integer;
    begin
        if not Evaluate(Major, SelectStr(1, ConvertStr(VersionText, '.', ','))) then
            exit(0);
        exit(Major);
    end;

    local procedure AddLine(var CheckLines: Record "Repro Kit Check Line" temporary; Severity: Enum "Repro Kit Check Severity"; Description: Text)
    begin
        CheckLines.Init();
        CheckLines."Entry No." := CheckLines.Count() + 1;
        CheckLines.Severity := Severity;
        CheckLines.Description := CopyStr(Description, 1, MaxStrLen(CheckLines.Description));
        CheckLines.Insert();
    end;
}
