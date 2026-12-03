namespace ReproKit;

page 98524 "Repro Kit Import Check"
{
    Caption = 'Repro Kit Import Check';
    ApplicationArea = All;
    PageType = List;
    SourceTable = "Repro Kit Check Line";
    SourceTableTemporary = true;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;
    ModifyAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(Severity; Rec.Severity)
                {
                    StyleExpr = SeverityStyle;
                }
                field(Description; Rec.Description)
                {
                }
            }
        }
    }

    var
        SeverityStyle: Text;

    procedure SetLines(var CheckLines: Record "Repro Kit Check Line" temporary)
    begin
        Rec.Reset();
        Rec.DeleteAll();
        if CheckLines.FindSet() then
            repeat
                Rec := CheckLines;
                Rec.Insert();
            until CheckLines.Next() = 0;
    end;

    trigger OnAfterGetRecord()
    begin
        SeverityStyle := Format(PageStyle::Standard);
        if Rec.Severity = Rec.Severity::Blocking then
            SeverityStyle := Format(PageStyle::Unfavorable);
        if Rec.Severity = Rec.Severity::Warning then
            SeverityStyle := Format(PageStyle::Attention);
    end;
}
