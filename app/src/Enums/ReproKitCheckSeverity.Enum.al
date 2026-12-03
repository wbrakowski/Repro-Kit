namespace ReproKit;

enum 98521 "Repro Kit Check Severity"
{
    Caption = 'Repro Kit Check Severity';
    Extensible = false;

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; Warning)
    {
        Caption = 'Warning';
    }
    value(2; Blocking)
    {
        Caption = 'Blocking';
    }
}
