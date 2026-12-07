namespace ReproKit;

enum 98505 "Repro Kit Reason"
{
    Caption = 'Repro Kit Reason';
    Extensible = false;

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; Root)
    {
        Caption = 'Root';
    }
    value(2; Reference)
    {
        Caption = 'Reference';
    }
    value(3; Detail)
    {
        Caption = 'Detail';
    }
    value(4; "Small Table")
    {
        Caption = 'Small Table';
    }
    value(5; "Dimension Set")
    {
        Caption = 'Dimension Set';
    }
    value(6; Skipped)
    {
        Caption = 'Skipped';
    }
    value(7; "Entry Pack")
    {
        Caption = 'Entry Pack';
    }
}
