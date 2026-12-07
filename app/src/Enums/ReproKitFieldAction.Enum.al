namespace ReproKit;

enum 98538 "Repro Kit Field Action"
{
    Caption = 'Repro Kit Field Action';
    Extensible = false;

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; Replace)
    {
        Caption = 'Replace';
    }
    value(2; Keep)
    {
        Caption = 'Keep';
    }
}
