namespace ReproKit;

table 98503 "Repro Company Marker"
{
    Caption = 'Repro Company Marker';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            ToolTip = 'Specifies the primary key of the marker record. There is only one per company.';
        }
        field(2; "Kit Id"; Guid)
        {
            Caption = 'Kit Id';
            ToolTip = 'Specifies the id of the kit that created this company.';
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
