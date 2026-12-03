namespace ReproKit;

codeunit 98510 "Repro Kit Mgt."
{
    procedure SetRootRecord(var ReproKit: Record "Repro Kit"; var RootRef: RecordRef)
    begin
        RootRef.SetRecFilter();
        ReproKit."Root Filter" := CopyStr(RootRef.GetView(false), 1, MaxStrLen(ReproKit."Root Filter"));
    end;

    procedure Collect(var ReproKit: Record "Repro Kit")
    var
        Collector: Codeunit "Repro Kit Collector";
    begin
        Collector.Collect(ReproKit);
    end;

    procedure ExportToFile(var ReproKit: Record "Repro Kit")
    var
        Exporter: Codeunit "Repro Kit Exporter";
    begin
        Exporter.Export(ReproKit);
    end;

    procedure CreateCompany(var ReproKit: Record "Repro Kit")
    var
        Collector: Codeunit "Repro Kit Collector";
        Copier: Codeunit "Repro Kit Copier";
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        ReproCompanyMgt.CheckCanCreate(ReproKit);
        Collector.Collect(ReproKit);
        Collector.GetRecords(TempReproKitRecord);
        ReproCompanyMgt.CreateCompany(ReproKit);
        Copier.CopyKit(ReproKit, TempReproKitRecord);
        ReproKit.Status := ReproKit.Status::"Company Created";
        ReproKit.Modify(false);
        Commit();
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
