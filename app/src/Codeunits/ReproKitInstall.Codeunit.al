namespace ReproKit;

using System.Upgrade;

codeunit 98548 "Repro Kit Install"
{
    Subtype = Install;
    Access = Internal;

    // A new installation has nothing to upgrade, so the upgrade steps are marked as done.
    trigger OnInstallAppPerDatabase()
    var
        ReproKitUpgrade: Codeunit "Repro Kit Upgrade";
        UpgradeTag: Codeunit "Upgrade Tag";
        ModuleInfo: ModuleInfo;
    begin
        NavApp.GetCurrentModuleInfo(ModuleInfo);
        if ModuleInfo.DataVersion() <> Version.Create(0, 0, 0, 0) then
            exit;
        if not UpgradeTag.HasDatabaseUpgradeTag(ReproKitUpgrade.GetAnonymizeTag()) then
            UpgradeTag.SetDatabaseUpgradeTag(ReproKitUpgrade.GetAnonymizeTag());
    end;
}
