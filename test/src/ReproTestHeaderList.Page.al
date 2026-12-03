namespace ReproKit.Test;

page 98609 "Repro Test Header List"
{
    PageType = List;
    SourceTable = "Repro Test Header";
    UsageCategory = None;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(Headers)
            {
                field("Code"; Rec."Code")
                {
                }
            }
        }
    }
}
