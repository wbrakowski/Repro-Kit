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
