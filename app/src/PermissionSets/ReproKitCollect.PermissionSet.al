namespace ReproKit;

using System.Apps;

permissionset 98515 "Repro Kit - Collect"
{
    Caption = 'Repro Kit - Collect';
    Assignable = true;

    Permissions =
        // The kit file names the installed apps and the import check compares them. The basic permission sets do not grant direct read on this table.
        tabledata "NAV App Installed App" = R,
        table "Repro Kit" = X,
        tabledata "Repro Kit" = RIMD,
        table "Repro Kit Table" = X,
        tabledata "Repro Kit Table" = RIMD,
        table "Repro Kit Record" = X,
        tabledata "Repro Kit Record" = RIMD,
        table "Repro Kit Log" = X,
        tabledata "Repro Kit Log" = RIMD,
        table "Repro Kit Census" = X,
        tabledata "Repro Kit Census" = RIMD,
        table "Repro Kit Census Chunk" = X,
        tabledata "Repro Kit Census Chunk" = RIMD,
        codeunit "Repro Kit Census Worker" = X,
        table "Repro Kit Work Record" = X,
        tabledata "Repro Kit Work Record" = RIMD,
        table "Repro Kit Run" = X,
        tabledata "Repro Kit Run" = RIMD,
        codeunit "Repro Kit Collect Worker" = X,
        codeunit "Repro Kit Collect Runner" = X,
        table "Repro Kit Field Rule" = X,
        tabledata "Repro Kit Field Rule" = R,
        table "Repro Kit Personal Field" = X,
        tabledata "Repro Kit Personal Field" = RIMD,
        codeunit "Repro Kit Anonymizer" = X,
        codeunit "Repro Kit Field Classifier" = X,
        codeunit "Repro Kit Install" = X,
        codeunit "Repro Kit Upgrade" = X,
        page "Repro Kit Personal Fields" = X,
        table "Repro Kit Pack Table" = X,
        tabledata "Repro Kit Pack Table" = RIMD,
        codeunit "Repro Kit Entry Packs" = X,
        codeunit "Repro Kit Collector" = X,
        codeunit "Repro Kit Exporter" = X,
        codeunit "Repro Kit Log Mgt." = X,
        codeunit "Repro Kit Value Converter" = X,
        codeunit "Repro Kit Mgt." = X,
        codeunit "Repro Kit Relation Reader" = X,
        page "Repro Kit Card" = X,
        page "Repro Kit Log" = X,
        page "Repro Kit Tables" = X,
        page "Repro Kits" = X;
}
