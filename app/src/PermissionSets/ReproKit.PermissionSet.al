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
        table "Repro Kit Check Line" = X,
        tabledata "Repro Kit Check Line" = RIMD,
        table "Repro Company Marker" = X,
        tabledata "Repro Company Marker" = RIMD,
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
        codeunit "Repro Company Mgt." = X,
        codeunit "Repro Kit Collector" = X,
        codeunit "Repro Kit Compatibility" = X,
        codeunit "Repro Kit Copier" = X,
        codeunit "Repro Kit Exporter" = X,
        codeunit "Repro Kit Import Writer" = X,
        codeunit "Repro Kit Importer" = X,
        codeunit "Repro Kit Json" = X,
        codeunit "Repro Kit Log Mgt." = X,
        codeunit "Repro Kit Mgt." = X,
        codeunit "Repro Kit Record Writer" = X,
        codeunit "Repro Kit Relation Reader" = X,
        codeunit "Repro Kit Value Converter" = X,
        page "Repro Kit Card" = X,
        page "Repro Kit Import Check" = X,
        page "Repro Kit Log" = X,
        page "Repro Kit Tables" = X,
        page "Repro Kits" = X;
}
