namespace ReproKit;

enum 98504 "Repro Kit Status"
{
    Caption = 'Repro Kit Status';
    Extensible = false;

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; New)
    {
        Caption = 'New';
    }
    value(2; Collected)
    {
        Caption = 'Collected';
    }
    value(3; "Company Created")
    {
        Caption = 'Company Created';
    }
    value(4; "Company Deleted")
    {
        Caption = 'Company Deleted';
    }
}
