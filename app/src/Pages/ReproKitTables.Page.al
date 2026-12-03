namespace ReproKit;

page 98513 "Repro Kit Tables"
{
    Caption = 'Repro Kit Tables';
    ApplicationArea = All;
    PageType = ListPart;
    SourceTable = "Repro Kit Table";
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;
    ModifyAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Tables)
            {
                field("Table ID"; Rec."Table ID")
                {
                }
                field("Table Caption"; Rec."Table Caption")
                {
                }
                field(Reason; Rec.Reason)
                {
                }
                field("No. of Records"; Rec."No. of Records")
                {
                }
                field(Truncated; Rec.Truncated)
                {
                    StyleExpr = TruncatedStyle;
                }
                field("No. of Copied Records"; Rec."No. of Copied Records")
                {
                }
                field("No. of Failed Records"; Rec."No. of Failed Records")
                {
                }
                field("Skip Reason"; Rec."Skip Reason")
                {
                }
            }
        }
    }

    var
        TruncatedStyle: Text;

    trigger OnAfterGetRecord()
    begin
        TruncatedStyle := Format(PageStyle::None);
        if Rec.Truncated then
            TruncatedStyle := Format(PageStyle::Attention);
    end;
}
