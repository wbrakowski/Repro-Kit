namespace ReproKit;

table 98502 "Repro Kit Record"
{
    Caption = 'Repro Kit Record';
    DataClassification = SystemMetadata;
    TableType = Temporary;

    fields
    {
        field(1; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            ToolTip = 'Specifies the number of the table of the record.';
        }
        field(2; "Record System Id"; Guid)
        {
            Caption = 'Record System Id';
            ToolTip = 'Specifies the system id of the record.';
        }
        field(3; Reason; Enum "Repro Kit Reason")
        {
            Caption = 'Reason';
            ToolTip = 'Specifies why the record is part of the kit.';
            InitValue = Root;

            trigger OnValidate()
            begin
                TestField(Reason);
            end;
        }
        field(4; Processed; Boolean)
        {
            Caption = 'Processed';
            ToolTip = 'Specifies that the relations of the record have been followed.';
        }
    }

    keys
    {
        key(PK; "Table ID", "Record System Id")
        {
            Clustered = true;
        }
        key(Work; Processed)
        {
        }
    }
}
