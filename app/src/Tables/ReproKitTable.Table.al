namespace ReproKit;

table 98501 "Repro Kit Table"
{
    Caption = 'Repro Kit Table';
    DataClassification = CustomerContent;
    DataPerCompany = false;
    LookupPageId = "Repro Kit Tables";
    DrillDownPageId = "Repro Kit Tables";

    fields
    {
        field(1; "Kit Code"; Code[20])
        {
            Caption = 'Kit Code';
            ToolTip = 'Specifies the kit the table line belongs to.';
            TableRelation = "Repro Kit";
        }
        field(2; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            ToolTip = 'Specifies the number of the table.';
        }
        field(3; "Table Caption"; Text[250])
        {
            Caption = 'Table Caption';
            ToolTip = 'Specifies the caption of the table.';
        }
        field(4; Reason; Enum "Repro Kit Reason")
        {
            Caption = 'Reason';
            ToolTip = 'Specifies why the records of the table are part of the kit.';
            InitValue = Root;

            trigger OnValidate()
            begin
                TestField(Reason);
            end;
        }
        field(5; "No. of Records"; Integer)
        {
            Caption = 'No. of Records';
            ToolTip = 'Specifies how many records of the table are part of the kit.';
        }
        field(6; Truncated; Boolean)
        {
            Caption = 'Truncated';
            ToolTip = 'Specifies that a limit stopped the collection, so records of the table are missing.';
        }
        field(7; "No. of Copied Records"; Integer)
        {
            Caption = 'No. of Copied Records';
            ToolTip = 'Specifies how many records were copied into the company of the kit.';
        }
        field(8; "No. of Failed Records"; Integer)
        {
            Caption = 'No. of Failed Records';
            ToolTip = 'Specifies how many records could not be copied into the company of the kit.';
        }
        field(9; "Skip Reason"; Text[250])
        {
            Caption = 'Skip Reason';
            ToolTip = 'Specifies why the table is skipped or what else is worth knowing about it.';
        }
    }

    keys
    {
        key(PK; "Kit Code", "Table ID")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Table ID", "Table Caption", Reason)
        {
        }
        fieldgroup(Brick; "Table ID", "Table Caption", "No. of Records")
        {
        }
    }
}
