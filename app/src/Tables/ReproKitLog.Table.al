namespace ReproKit;

table 98527 "Repro Kit Log"
{
    Caption = 'Repro Kit Log';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            ToolTip = 'Specifies the number of the log entry.';
            AutoIncrement = true;
        }
        field(2; "Logged At"; DateTime)
        {
            Caption = 'Logged At';
            ToolTip = 'Specifies when the step started.';
        }
        field(3; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            ToolTip = 'Specifies the table the step works on.';
        }
        field(4; Message; Text[250])
        {
            Caption = 'Message';
            ToolTip = 'Specifies what the step does.';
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
