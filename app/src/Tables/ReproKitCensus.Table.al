namespace ReproKit;

table 98531 "Repro Kit Census"
{
    Caption = 'Repro Kit Census';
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
        field(3; Records; Integer)
        {
            Caption = 'Records';
        }
        field(4; "Is Entry Table"; Boolean)
        {
            Caption = 'Is Entry Table';
        }
        field(5; "Can Read"; Boolean)
        {
            Caption = 'Can Read';
        }
        field(6; Failed; Boolean)
        {
            Caption = 'Failed';
        }
        field(7; "Error Text"; Text[250])
        {
            Caption = 'Error Text';
        }
    }

    keys
    {
        key(PK; "Kit Code", "Table ID")
        {
            Clustered = true;
        }
    }
}
