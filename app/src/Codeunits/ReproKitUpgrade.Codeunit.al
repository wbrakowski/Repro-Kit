namespace ReproKit;

codeunit 98544 "Repro Kit Upgrade"
{
    Subtype = Upgrade;

    trigger OnUpgradePerDatabase()
    begin
        SwitchOnAnonymization();
    end;

    // Kits from before version 0.2 get the new default, otherwise they would export real data without anyone choosing that.
    local procedure SwitchOnAnonymization()
    var
        ReproKit: Record "Repro Kit";
        ModuleInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(ModuleInfo);
        if ModuleInfo.DataVersion() >= Version.Create(0, 2, 0, 0) then
            exit;
        ReproKit.ModifyAll("Anonymize on Export", true, false);
    end;
}
