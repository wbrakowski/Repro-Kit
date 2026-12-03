namespace ReproKit;

table 98519 "Repro Kit Check Line"
{
    Caption = 'Repro Kit Check Line';
    DataClassification = SystemMetadata;
    TableType = Temporary;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            ToolTip = 'Specifies the number of the line.';
        }
        field(2; Severity; Enum "Repro Kit Check Severity")
        {
            Caption = 'Severity';
            ToolTip = 'Specifies whether the finding only warns or stops the import.';
            InitValue = "Warning";

            trigger OnValidate()
            begin
                TestField(Severity);
            end;
        }
        field(3; Description; Text[250])
        {
            Caption = 'Description';
            ToolTip = 'Specifies what the check found.';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Entry No.", Severity, Description)
        {
        }
        fieldgroup(Brick; "Entry No.", Severity, Description)
        {
        }
    }
}
