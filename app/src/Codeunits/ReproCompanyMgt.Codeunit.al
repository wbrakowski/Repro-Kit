namespace ReproKit;

using System.Environment;

codeunit 98509 "Repro Company Mgt."
{
    var
        CompanyPrefixTok: Label 'REPRO-', Locked = true;
        ProductionErr: Label 'Repro companies cannot be created or deleted in a production environment.';
        KitHasCompanyErr: Label 'The kit %1 already has the company %2.', Comment = '%1=kit code, %2=company name';
        CompanyExistsErr: Label 'The company %1 already exists.', Comment = '%1=company name';
        WrongPrefixErr: Label 'Only companies whose name starts with %1 can be deleted.', Comment = '%1=name prefix';
        NoCompanyErr: Label 'The kit has no company to delete.';
        CompanyNotFoundErr: Label 'The company %1 does not exist.', Comment = '%1=company name';
        NoRegisterEntryErr: Label 'The company %1 was not created by a kit. It is not in the register.', Comment = '%1=company name';
        DifferentCompanyIdErr: Label 'The company %1 is not the company the kit created. The company ids differ.', Comment = '%1=company name';
        MarkerMissingErr: Label 'The company %1 does not carry the marker of its kit.', Comment = '%1=company name';
        CurrentCompanyErr: Label 'You cannot delete the company you are signed in to.';
        NoCompanyPermissionErr: Label 'You do not have permission to create and delete companies. The permission set Repro Kit does not include it. Standard permission sets such as D365 BUS FULL ACCESS do.';
        NoMarkerPermissionErr: Label 'Creating and deleting a repro company needs the permission set Repro Kit. Repro Kit - Collect is not enough.';

    procedure BuildCompanyName(KitCode: Code[20]): Text[30]
    begin
        exit(CopyStr(CompanyPrefixTok + UpperCase(KitCode), 1, 30));
    end;

    procedure CheckCanCreate(ReproKit: Record "Repro Kit")
    var
        Company: Record Company;
        CompanyNameToCreate: Text[30];
    begin
        CheckNotProduction();
        CheckPermissions();
        if not IsNullGuid(ReproKit."Company Id") then
            Error(KitHasCompanyErr, ReproKit.Code, ReproKit."Company Name");
        CompanyNameToCreate := BuildCompanyName(ReproKit.Code);
        if Company.Get(CompanyNameToCreate) then
            Error(CompanyExistsErr, CompanyNameToCreate);
    end;

    procedure CreateCompany(var ReproKit: Record "Repro Kit")
    var
        Company: Record Company;
        ReproCompanyMarker: Record "Repro Company Marker";
    begin
        CheckCanCreate(ReproKit);
        Company.Init();
        Company.Name := BuildCompanyName(ReproKit.Code);
        Company."Display Name" := Company.Name;
        Company.Insert(false);

        // Same transaction as the company: when the marker cannot be written, no company without a marker stays behind.
        ReproCompanyMarker.ChangeCompany(Company.Name);
        ReproCompanyMarker.Init();
        ReproCompanyMarker."Kit Id" := ReproKit."Kit Id";
        ReproCompanyMarker.Insert(false);

        ReproKit."Company Name" := Company.Name;
        ReproKit."Company Id" := Company.SystemId;
        ReproKit.Modify(false);
        Commit();
    end;

    procedure DeleteCompany(CompanyNameToDelete: Text[30])
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
    begin
        CheckNotProduction();
        CheckPermissions();
        if CompanyNameToDelete = '' then
            Error(NoCompanyErr);
        if CompanyNameToDelete = CompanyName() then
            Error(CurrentCompanyErr);
        if CopyStr(UpperCase(CompanyNameToDelete), 1, StrLen(CompanyPrefixTok)) <> CompanyPrefixTok then
            Error(WrongPrefixErr, CompanyPrefixTok);
        if not Company.Get(CompanyNameToDelete) then
            Error(CompanyNotFoundErr, CompanyNameToDelete);
        ReproKit.SetRange("Company Name", CompanyNameToDelete);
        if not ReproKit.FindFirst() then
            Error(NoRegisterEntryErr, CompanyNameToDelete);
        if ReproKit."Company Id" <> Company.SystemId then
            Error(DifferentCompanyIdErr, CompanyNameToDelete);
        CheckMarker(CompanyNameToDelete, ReproKit."Kit Id");

        Company.Delete(false);
        ReproKit.Status := ReproKit.Status::"Company Deleted";
        Clear(ReproKit."Company Id");
        ReproKit.Modify(false);
        Commit();
    end;

    local procedure CheckMarker(CompanyNameToCheck: Text[30]; KitId: Guid)
    var
        ReproCompanyMarker: Record "Repro Company Marker";
    begin
        ReproCompanyMarker.ChangeCompany(CompanyNameToCheck);
        if not ReproCompanyMarker.FindFirst() then
            Error(MarkerMissingErr, CompanyNameToCheck);
        if ReproCompanyMarker."Kit Id" <> KitId then
            Error(MarkerMissingErr, CompanyNameToCheck);
    end;

    local procedure CheckPermissions()
    var
        Company: Record Company;
        ReproCompanyMarker: Record "Repro Company Marker";
    begin
        if not Company.WritePermission() then
            Error(NoCompanyPermissionErr);
        if not ReproCompanyMarker.WritePermission() then
            Error(NoMarkerPermissionErr);
    end;

    local procedure CheckNotProduction()
    var
        EnvironmentInformation: Codeunit "Environment Information";
    begin
        if EnvironmentInformation.IsSaaS() and EnvironmentInformation.IsProduction() then
            Error(ProductionErr);
    end;
}
