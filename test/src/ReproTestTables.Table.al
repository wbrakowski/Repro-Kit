namespace ReproKit.Test;

table 98600 "Repro Test Header"
{
    DataClassification = SystemMetadata;
    LookupPageId = "Repro Test Header List";

    fields
    {
        field(1; "Code"; Code[20])
        {
        }
        field(2; Description; Text[50])
        {
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }
}

table 98601 "Repro Test Item"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "No."; Code[20])
        {
        }
        field(2; Description; Text[50])
        {
        }
        field(3; "Related Item No."; Code[20])
        {
            TableRelation = "Repro Test Item";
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

table 98602 "Repro Test Line"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Header Code"; Code[20])
        {
            TableRelation = "Repro Test Header";
        }
        field(2; "Line No."; Integer)
        {
        }
        field(3; Type; Enum "Repro Test Line Type")
        {
        }
        field(4; "No."; Code[20])
        {
            TableRelation = if (Type = const(Item)) "Repro Test Item"
            else if (Type = const(Header)) "Repro Test Header"
            else if (Type = filter(Other | Extra)) "Repro Test Setup";
        }
        field(5; Quantity; Decimal)
        {
        }
        field(6; Period; DateFormula)
        {
        }
        field(7; Length; Duration)
        {
        }
        field(8; "Due Date"; Date)
        {
        }
        field(9; "Reference Id"; Guid)
        {
        }
        field(10; Mode; Option)
        {
            OptionMembers = First,Second;
        }
        field(11; Description; Text[50])
        {
        }
    }

    keys
    {
        key(PK; "Header Code", "Line No.")
        {
            Clustered = true;
        }
    }
}

table 98603 "Repro Test Link"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Header Code"; Code[20])
        {
            TableRelation = "Repro Test Header";
        }
        field(2; "Item No."; Code[20])
        {
            TableRelation = "Repro Test Item";
        }
    }

    keys
    {
        key(PK; "Header Code", "Item No.")
        {
            Clustered = true;
        }
    }
}

table 98604 "Repro Test Entry"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
        }
        field(2; "Header Code"; Code[20])
        {
            TableRelation = "Repro Test Header";
        }
        field(3; "Item No."; Code[20])
        {
            TableRelation = "Repro Test Item";
        }
        field(4; Open; Boolean)
        {
        }
        field(5; Quantity; Decimal)
        {
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
    }
}

table 98625 "Repro Test Entry Detail"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
        }
        field(2; "Test Entry No."; Integer)
        {
            TableRelation = "Repro Test Entry";
        }
        field(3; Amount; Decimal)
        {
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
    }
}

table 98605 "Repro Test Setup"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}

table 98606 "Repro Test Doc Header"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Document Type"; Code[10])
        {
        }
        field(2; "No."; Code[20])
        {
        }
    }

    keys
    {
        key(PK; "Document Type", "No.")
        {
            Clustered = true;
        }
    }
}

table 98607 "Repro Test Doc Line"
{
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Document Type"; Code[10])
        {
        }
        field(2; "Document No."; Code[20])
        {
            TableRelation = "Repro Test Doc Header"."No.";
        }
        field(3; "Line No."; Integer)
        {
        }
    }

    keys
    {
        key(PK; "Document Type", "Document No.", "Line No.")
        {
            Clustered = true;
        }
    }
}
