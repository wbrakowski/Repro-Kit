namespace ReproKit;

table 98534 "Repro Kit Run"
{
    Caption = 'Repro Kit Run';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Kit Code"; Code[20])
        {
            Caption = 'Kit Code';
        }
        field(2; Finished; Boolean)
        {
            Caption = 'Finished';
        }
        field(3; Failed; Boolean)
        {
            Caption = 'Failed';
        }
        field(4; "Error Text"; Text[2048])
        {
            Caption = 'Error Text';
        }
    }

    keys
    {
        key(PK; "Kit Code")
        {
            Clustered = true;
        }
    }
}
