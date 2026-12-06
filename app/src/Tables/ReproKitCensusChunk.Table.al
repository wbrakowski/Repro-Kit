namespace ReproKit;

table 98530 "Repro Kit Census Chunk"
{
    Caption = 'Repro Kit Census Chunk';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "Kit Code"; Code[20])
        {
            Caption = 'Kit Code';
        }
        field(3; "From Table ID"; Integer)
        {
            Caption = 'From Table ID';
        }
        field(4; "To Table ID"; Integer)
        {
            Caption = 'To Table ID';
        }
        field(5; "Small Table Limit"; Integer)
        {
            Caption = 'Small Table Limit';
        }
        field(6; "Current Table ID"; Integer)
        {
            Caption = 'Current Table ID';
        }
        field(7; Finished; Boolean)
        {
            Caption = 'Finished';
        }
        field(8; Diagnose; Boolean)
        {
            Caption = 'Diagnose';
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
