namespace ReproKit;

table 98546 "Repro Kit Pack Table"
{
    Caption = 'Repro Kit Pack Table';
    DataClassification = SystemMetadata;
    TableType = Temporary;

    fields
    {
        field(1; Pack; Enum "Repro Kit Entry Pack")
        {
            Caption = 'Pack';
            ToolTip = 'Specifies the entry pack the table belongs to.';
        }
        field(2; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            ToolTip = 'Specifies the entry table.';
        }
        field(3; "Anchor Table ID"; Integer)
        {
            Caption = 'Anchor Table ID';
            ToolTip = 'Specifies the table of the records the entries are taken for, for example the item table.';
        }
        field(4; "Link Field No."; Integer)
        {
            Caption = 'Link Field No.';
            ToolTip = 'Specifies the field of the entry table that holds the number of the anchor record or, with a parent table, the number of the parent entry.';
        }
        field(5; "Parent Table ID"; Integer)
        {
            Caption = 'Parent Table ID';
            ToolTip = 'Specifies the entry table whose entries this table belongs to. Empty when the table is linked to the anchor record itself.';
        }
        field(6; "Open Field No."; Integer)
        {
            Caption = 'Open Field No.';
            ToolTip = 'Specifies the Boolean field that marks an entry as open. When set, only open entries are taken.';
        }
        field(7; "Last Record Only"; Boolean)
        {
            Caption = 'Last Record Only';
            ToolTip = 'Specifies that only the record with the highest key is taken, so that new entries get free numbers in the new company.';
        }
    }

    keys
    {
        key(PK; Pack, "Table ID")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; Pack, "Table ID", "Anchor Table ID")
        {
        }
        fieldgroup(Brick; Pack, "Table ID", "Anchor Table ID")
        {
        }
    }
}
