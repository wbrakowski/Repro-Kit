namespace ReproKit;

permissionset 98514 "Repro Kit"
{
    Caption = 'Repro Kit';
    Assignable = true;

    Permissions =
        table "Repro Kit" = X,
        tabledata "Repro Kit" = RIMD,
        table "Repro Kit Table" = X,
        tabledata "Repro Kit Table" = RIMD,
        table "Repro Kit Record" = X,
        tabledata "Repro Kit Record" = RIMD,
        table "Repro Company Marker" = X,
        tabledata "Repro Company Marker" = RIMD,
        codeunit "Repro Company Mgt." = X,
        codeunit "Repro Kit Collector" = X,
        codeunit "Repro Kit Copier" = X,
        codeunit "Repro Kit Exporter" = X,
        codeunit "Repro Kit Mgt." = X,
        codeunit "Repro Kit Record Writer" = X,
        codeunit "Repro Kit Relation Reader" = X,
        codeunit "Repro Kit Value Converter" = X,
        page "Repro Kit Card" = X,
        page "Repro Kit Tables" = X,
        page "Repro Kits" = X;
}
