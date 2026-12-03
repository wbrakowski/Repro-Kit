namespace ReproKit;

permissionset 98515 "Repro Kit - Collect"
{
    Caption = 'Repro Kit - Collect';
    Assignable = true;

    Permissions =
        table "Repro Kit" = X,
        tabledata "Repro Kit" = RIMD,
        table "Repro Kit Table" = X,
        tabledata "Repro Kit Table" = RIMD,
        table "Repro Kit Record" = X,
        tabledata "Repro Kit Record" = RIMD,
        codeunit "Repro Kit Collector" = X,
        codeunit "Repro Kit Exporter" = X,
        codeunit "Repro Kit Value Converter" = X,
        codeunit "Repro Kit Mgt." = X,
        codeunit "Repro Kit Relation Reader" = X,
        page "Repro Kit Card" = X,
        page "Repro Kit Tables" = X,
        page "Repro Kits" = X;
}
