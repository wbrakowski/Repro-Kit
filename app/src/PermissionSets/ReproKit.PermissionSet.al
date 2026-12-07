namespace ReproKit;

permissionset 98514 "Repro Kit"
{
    Caption = 'Repro Kit';
    Assignable = true;
    IncludedPermissionSets = "Repro Kit - Collect";

    Permissions =
        tabledata "Repro Kit Field Rule" = IMD,
        table "Repro Kit Check Line" = X,
        tabledata "Repro Kit Check Line" = RIMD,
        table "Repro Company Marker" = X,
        tabledata "Repro Company Marker" = RIMD,
        codeunit "Repro Company Mgt." = X,
        codeunit "Repro Kit Compatibility" = X,
        codeunit "Repro Kit Copier" = X,
        codeunit "Repro Kit Import Writer" = X,
        codeunit "Repro Kit Importer" = X,
        codeunit "Repro Kit Json" = X,
        codeunit "Repro Kit Record Writer" = X,
        page "Repro Kit Import Check" = X;
}
