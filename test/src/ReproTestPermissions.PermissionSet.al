namespace ReproKit.Test;

using System.Environment;

// Two things that LOGIN, SYSTEM APP - BASIC and D365 BASIC give every user: execute on all objects and the list of companies.
// Excluding the set Repro Kit here did not take its objects away once that set included Repro Kit - Collect (BC 29.1, cause not known).
permissionset 98632 "Repro Test Objects"
{
    Caption = 'Repro Test Objects', Locked = true;
    Assignable = true;

    Permissions =
        tabledata Company = R,
        table * = X,
        codeunit * = X,
        page * = X,
        report * = X,
        query * = X,
        xmlport * = X;
}

permissionset 98633 "Repro Test No Detail"
{
    Caption = 'Repro Test No Detail', Locked = true;
    Assignable = true;

    Permissions =
        tabledata "Repro Test Header" = R,
        tabledata "Repro Test Item" = R,
        tabledata "Repro Test Line" = R,
        tabledata "Repro Test Link" = R,
        tabledata "Repro Test Entry" = R,
        tabledata "Repro Test Setup" = R,
        tabledata "Repro Test Doc Header" = R,
        tabledata "Repro Test Doc Line" = R,
        tabledata "Repro Test Person" = R,
        tabledata "Repro Test Person Doc" = R,
        tabledata "Repro Test Named" = R,
        tabledata "Repro Test User Setup" = R,
        tabledata "Repro Test User Doc" = R,
        tabledata "Repro Test User Link" = R,
        tabledata "Repro Test User Team" = R,
        tabledata "Repro Test Values" = R;
}

permissionset 98634 "Repro Test Tables"
{
    Caption = 'Repro Test Tables', Locked = true;
    Assignable = true;
    IncludedPermissionSets = "Repro Test No Detail";

    Permissions =
        tabledata "Repro Test Entry Detail" = R;
}
