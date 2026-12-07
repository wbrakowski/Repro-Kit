namespace ReproKit;

codeunit 98510 "Repro Kit Mgt."
{
    var
        PickFileTxt: Label 'Select the kit file', Locked = true;
        FileFilterTxt: Label 'Repro Kit (*.reprokit)|*.reprokit', Locked = true;
        ImportedMsg: Label 'The kit %1 was imported into the company %2.', Comment = '%1=kit code, %2=company name';
        BlockedErr: Label 'The kit cannot be imported. Resolve the blocking findings first.';
        ImportedKitErr: Label 'The kit %1 was imported from a file. Its records exist only in the file, not in this environment. Import the file again to get a new company.', Comment = '%1=kit code';
        KeptFieldsMsg: Label 'The file is marked as anonymized, but %1 personal fields keep their real values because of keep rules. Keep rules hold for all kits of this environment. The action Personal Fields on the kit card shows them.', Comment = '%1=number of fields';

    procedure SetRootRecord(var ReproKit: Record "Repro Kit"; var RootRef: RecordRef)
    begin
        RootRef.SetRecFilter();
        ReproKit."Root Filter" := CopyStr(RootRef.GetView(false), 1, MaxStrLen(ReproKit."Root Filter"));
    end;

    procedure Collect(var ReproKit: Record "Repro Kit")
    var
        Collector: Codeunit "Repro Kit Collector";
    begin
        CheckNotImported(ReproKit);
        Collector.Collect(ReproKit);
    end;

    procedure ExportToFile(var ReproKit: Record "Repro Kit")
    var
        Exporter: Codeunit "Repro Kit Exporter";
    begin
        CheckNotImported(ReproKit);
        Exporter.Export(ReproKit);
        if GuiAllowed() and (Exporter.GetKeptFieldCount() > 0) then
            Message(KeptFieldsMsg, Exporter.GetKeptFieldCount());
    end;

    procedure ImportFromFile()
    var
        Importer: Codeunit "Repro Kit Importer";
        CheckLines: Record "Repro Kit Check Line" temporary;
        ReproKit: Record "Repro Kit";
        InStr: InStream;
        FileName: Text;
    begin
        if not UploadIntoStream(PickFileTxt, '', FileFilterTxt, FileName, InStr) then
            exit;
        Importer.Open(InStr);
        Importer.Check(CheckLines);
        if not ConfirmCheck(CheckLines) then begin
            Importer.Close();
            exit;
        end;
        Importer.Import(ReproKit);
        Importer.Close();
        Message(ImportedMsg, ReproKit.Code, ReproKit."Company Name");
    end;

    local procedure ConfirmCheck(var CheckLines: Record "Repro Kit Check Line" temporary): Boolean
    var
        Compatibility: Codeunit "Repro Kit Compatibility";
        ImportCheck: Page "Repro Kit Import Check";
    begin
        if CheckLines.IsEmpty() then
            exit(true);
        ImportCheck.SetLines(CheckLines);
        if Compatibility.HasBlockingLines(CheckLines) then begin
            ImportCheck.RunModal();
            Error(BlockedErr);
        end;
        ImportCheck.LookupMode(true);
        exit(ImportCheck.RunModal() = Action::LookupOK);
    end;

    procedure CreateCompany(var ReproKit: Record "Repro Kit")
    var
        Collector: Codeunit "Repro Kit Collector";
        Copier: Codeunit "Repro Kit Copier";
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        CheckNotImported(ReproKit);
        ReproCompanyMgt.CheckCanCreate(ReproKit);
        Collector.Collect(ReproKit);
        Collector.GetRecords(TempReproKitRecord);
        ReproCompanyMgt.CreateCompany(ReproKit);
        Copier.CopyKit(ReproKit, TempReproKitRecord);
        ReproKit.Status := ReproKit.Status::"Company Created";
        ReproKit.Modify(false);
        Commit();
    end;

    local procedure CheckNotImported(ReproKit: Record "Repro Kit")
    begin
        if ReproKit.Origin = ReproKit.Origin::Imported then
            Error(ImportedKitErr, ReproKit.Code);
    end;

    procedure DeleteCompany(var ReproKit: Record "Repro Kit")
    var
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";
    begin
        ReproCompanyMgt.DeleteCompany(ReproKit."Company Name");
        ReproKit.Get(ReproKit.Code);
    end;

    procedure DeleteExpired(): Integer
    var
        ReproKit: Record "Repro Kit";
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";
        Deleted: Integer;
    begin
        ReproKit.SetRange(Keep, false);
        ReproKit.SetFilter("Delete After", '<>%1&<%2', 0D, Today());
        ReproKit.SetFilter("Company Name", '<>%1', '');
        if ReproKit.FindSet() then
            repeat
                if not IsNullGuid(ReproKit."Company Id") then begin
                    ReproCompanyMgt.DeleteCompany(ReproKit."Company Name");
                    Deleted += 1;
                end;
            until ReproKit.Next() = 0;
        exit(Deleted);
    end;
}
