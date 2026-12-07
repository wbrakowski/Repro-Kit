namespace ReproKit.Test;

using System.Security.AccessControl;

// The user name is the primary key here, like in the user setup of the base application.
table 98628 "Repro Test User Setup"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "User ID"; Code[50])
        {
            TableRelation = User."User Name";
            ValidateTableRelation = false;
        }
        field(2; Substitute; Code[50])
        {
            TableRelation = "Repro Test User Setup";
        }
        field(3; "Approval Limit"; Integer)
        {
        }
    }

    keys
    {
        key(PK; "User ID")
        {
            Clustered = true;
        }
    }
}

table 98629 "Repro Test User Doc"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "No."; Code[20])
        {
        }
        field(2; "User ID"; Code[50])
        {
            TableRelation = User."User Name";
            ValidateTableRelation = false;
        }
        field(3; "Assigned User ID"; Code[50])
        {
            TableRelation = "Repro Test User Setup";
        }
        field(4; "Posted By"; Code[50])
        {
            TableRelation = "Repro Test User Setup"."User ID";
        }
        field(5; "Created By User ID"; Code[50])
        {
        }
        field(6; "Device ID"; Code[20])
        {
        }
    }

    keys
    {
        key(PK; "No.")
        {
            Clustered = true;
        }
    }
}

// The user name hides behind several relations here: a chain of four fields, two fields that point to each other,
// and a relation to a table whose first key field is not the key field with the lowest number.
table 98630 "Repro Test User Link"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Line No."; Integer)
        {
        }
        field(2; "Link 1"; Code[50])
        {
            TableRelation = "Repro Test User Link"."Link 2";
            ValidateTableRelation = false;
        }
        field(3; "Link 2"; Code[50])
        {
            TableRelation = "Repro Test User Link"."Link 3";
            ValidateTableRelation = false;
        }
        field(4; "Link 3"; Code[50])
        {
            TableRelation = "Repro Test User Link"."Link 4";
            ValidateTableRelation = false;
        }
        field(5; "Link 4"; Code[50])
        {
            TableRelation = "Repro Test User Setup"."User ID";
            ValidateTableRelation = false;
        }
        field(6; "Loop B"; Code[50])
        {
            TableRelation = if ("Line No." = const(0)) "Repro Test User Link"."Loop A" else
            "Repro Test User Setup"."User ID";
            ValidateTableRelation = false;
        }
        field(7; "Loop A"; Code[50])
        {
            TableRelation = "Repro Test User Link"."Loop B";
            ValidateTableRelation = false;
        }
        field(8; "Team Member"; Code[50])
        {
            TableRelation = "Repro Test User Team";
            ValidateTableRelation = false;
        }
        field(9; "Team Code"; Code[20])
        {
        }
    }

    keys
    {
        key(PK; "Line No.")
        {
            Clustered = true;
        }
    }
}

table 98631 "Repro Test User Team"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Team Code"; Code[20])
        {
        }
        field(2; "User ID"; Code[50])
        {
            TableRelation = User."User Name";
            ValidateTableRelation = false;
        }
    }

    keys
    {
        key(PK; "User ID", "Team Code")
        {
            Clustered = true;
        }
    }
}
