namespace ReproKit;

enum 98520 "Repro Kit Origin"
{
    Caption = 'Repro Kit Origin';
    Extensible = false;

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; Collected)
    {
        Caption = 'Collected';
    }
    value(2; Imported)
    {
        Caption = 'Imported';
    }
}
