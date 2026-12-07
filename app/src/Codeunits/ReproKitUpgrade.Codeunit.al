namespace ReproKit;

using System.Upgrade;

codeunit 98544 "Repro Kit Upgrade"
{
    Subtype = Upgrade;
    Access = Internal;

    var
        AnonymizeTagTok: Label 'ReproKit-AnonymizeOnExport-20261207', Locked = true;

    trigger OnUpgradePerDatabase()
    var
        ModuleInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(ModuleInfo);
        SwitchOnAnonymization(GetAnonymizeTag(), ModuleInfo.DataVersion());
    end;

    procedure GetAnonymizeTag(): Code[250]
    begin
        exit(AnonymizeTagTok);
    end;

    // Kits from before version 0.2 get the new default, otherwise they would export real data without anyone choosing that.
    // Version 0.2.0.0 ran this step without a tag. There the version decides once, so a kit that was switched off on purpose stays off.
    procedure SwitchOnAnonymization(UpgradeTagCode: Code[250]; DataVersion: Version)
    var
        ReproKit: Record "Repro Kit";
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        if UpgradeTag.HasDatabaseUpgradeTag(UpgradeTagCode) then
            exit;
        if DataVersion < Version.Create(0, 2, 0, 0) then
            ReproKit.ModifyAll("Anonymize on Export", true, false);
        UpgradeTag.SetDatabaseUpgradeTag(UpgradeTagCode);
    end;
}
