namespace ReproKit;

table 98540 "Repro Kit Personal Field"
{
    Caption = 'Repro Kit Personal Field';
    DataClassification = SystemMetadata;
    TableType = Temporary;

    fields
    {
        field(1; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            ToolTip = 'Specifies the table of the field.';
        }
        field(2; "Field No."; Integer)
        {
            Caption = 'Field No.';
            ToolTip = 'Specifies the number of the field.';
        }
        field(3; "Table Caption"; Text[250])
        {
            Caption = 'Table Caption';
            ToolTip = 'Specifies the caption of the table.';
        }
        field(4; "Field Name"; Text[100])
        {
            Caption = 'Field Name';
            ToolTip = 'Specifies the name of the field. Personal fields are recognized by this name, user names also by the table the field points to.';
        }
        field(5; "Field Caption"; Text[100])
        {
            Caption = 'Field Caption';
            ToolTip = 'Specifies the caption of the field.';
        }
        field(6; Category; Enum "Repro Kit Field Category")
        {
            Caption = 'Category';
            ToolTip = 'Specifies why the field counts as personal data. Rule means that a rule asks for the field to be replaced. BLOB means that the content cannot be checked, so the field is left empty.';
        }
        field(7; Action; Enum "Repro Kit Field Action")
        {
            Caption = 'Action';
            ToolTip = 'Specifies what happens to the values of the field when a kit file is written. An empty action means the field is not personal data and stays as it is.';
        }
    }

    keys
    {
        key(PK; "Table ID", "Field No.")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Table Caption", "Field Caption", Category, Action)
        {
        }
        fieldgroup(Brick; "Table Caption", "Field Caption", Category, Action)
        {
        }
    }
}
