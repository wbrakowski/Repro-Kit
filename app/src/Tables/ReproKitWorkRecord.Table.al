namespace ReproKit;

table 98533 "Repro Kit Work Record"
{
    Caption = 'Repro Kit Work Record';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Kit Code"; Code[20])
        {
            Caption = 'Kit Code';
        }
        field(2; "Table ID"; Integer)
        {
            Caption = 'Table ID';
        }
        field(3; "Record System Id"; Guid)
        {
            Caption = 'Record System Id';
        }
        field(4; Reason; Enum "Repro Kit Reason")
        {
            Caption = 'Reason';
        }
    }

    keys
    {
        key(PK; "Kit Code", "Table ID", "Record System Id")
        {
            Clustered = true;
        }
    }
}
