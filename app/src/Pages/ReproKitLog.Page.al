namespace ReproKit;

page 98528 "Repro Kit Log"
{
    Caption = 'Repro Kit Log';
    ApplicationArea = All;
    UsageCategory = Lists;
    PageType = List;
    SourceTable = "Repro Kit Log";
    Editable = false;
    SourceTableView = sorting("Entry No.") order(descending);

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Entry No."; Rec."Entry No.")
                {
                }
                field("Logged At"; Rec."Logged At")
                {
                }
                field("Table ID"; Rec."Table ID")
                {
                }
                field(Message; Rec.Message)
                {
                }
            }
        }
    }
}
