namespace ReproKit;

page 98541 "Repro Kit Personal Fields"
{
    Caption = 'Repro Kit Personal Fields';
    ApplicationArea = All;
    PageType = List;
    SourceTable = "Repro Kit Personal Field";
    SourceTableTemporary = true;
    UsageCategory = None;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;
    ModifyAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Fields)
            {
                field("Table ID"; Rec."Table ID")
                {
                }
                field("Table Caption"; Rec."Table Caption")
                {
                }
                field("Field No."; Rec."Field No.")
                {
                }
                field("Field Name"; Rec."Field Name")
                {
                }
                field("Field Caption"; Rec."Field Caption")
                {
                }
                field(Category; Rec.Category)
                {
                }
                field(Action; Rec.Action)
                {
                    StyleExpr = ActionStyle;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(KeepField)
            {
                Caption = 'Keep';
                ToolTip = 'Keeps the real values of the selected field in kit files. Use this when the error you want to reproduce depends on the value. The decision holds for all kits of this environment. The file and the import check name the fields that are kept.';
                Image = Lock;
                Enabled = CanChangeRules;

                trigger OnAction()
                begin
                    SetAction(Rec.Action::Keep);
                end;
            }
            action(ReplaceField)
            {
                Caption = 'Replace';
                ToolTip = 'Replaces the values of the selected field in kit files. Use this for a field with personal data that was not recognized. The decision holds for all kits of this environment.';
                Image = Change;
                Enabled = CanChangeRules;

                trigger OnAction()
                begin
                    SetAction(Rec.Action::Replace);
                end;
            }
            action(ShowAllFields)
            {
                Caption = 'Show All Fields';
                ToolTip = 'Shows every field that could be replaced, also the ones that are not seen as personal data.';
                Image = ShowList;
                Visible = not ShowsAll;

                trigger OnAction()
                begin
                    SetShowAll(true);
                end;
            }
            action(ShowPersonalFields)
            {
                Caption = 'Show Personal Fields Only';
                ToolTip = 'Shows only the fields that are replaced or kept by a rule.';
                Image = FilterLines;
                Visible = ShowsAll;

                trigger OnAction()
                begin
                    SetShowAll(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(KeepField_Promoted; KeepField)
            {
            }
            actionref(ReplaceField_Promoted; ReplaceField)
            {
            }
            actionref(ShowAllFields_Promoted; ShowAllFields)
            {
            }
            actionref(ShowPersonalFields_Promoted; ShowPersonalFields)
            {
            }
        }
    }

    var
        Classifier: Codeunit "Repro Kit Field Classifier";
        ShowsAll: Boolean;
        CanChangeRules: Boolean;
        ActionStyle: Text;

    // The rules hold for the whole environment, so only a user who may write them gets the two actions.
    trigger OnOpenPage()
    var
        FieldRule: Record "Repro Kit Field Rule";
    begin
        CanChangeRules := FieldRule.WritePermission();
    end;

    procedure SetKit(ReproKit: Record "Repro Kit")
    begin
        Classifier.GetKitFields(ReproKit.Code, Rec);
        ApplyView();
    end;

    trigger OnAfterGetRecord()
    begin
        ActionStyle := Format(PageStyle::Standard);
        if Rec.Action = Rec.Action::Keep then
            ActionStyle := Format(PageStyle::Attention);
    end;

    local procedure ApplyView()
    begin
        Rec.Reset();
        if not ShowsAll then
            Rec.SetFilter(Action, '<>%1', Rec.Action::" ");
        if Rec.FindFirst() then;
    end;

    local procedure SetShowAll(NewShowsAll: Boolean)
    begin
        ShowsAll := NewShowsAll;
        ApplyView();
        CurrPage.Update(false);
    end;

    local procedure SetAction(NewAction: Enum "Repro Kit Field Action")
    var
        TableID: Integer;
        FieldNo: Integer;
    begin
        TableID := Rec."Table ID";
        FieldNo := Rec."Field No.";
        Classifier.SetAction(TableID, FieldNo, NewAction);
        Classifier.GetFields(TableID, Rec);
        if not ShowsAll then
            Rec.SetFilter(Action, '<>%1', Rec.Action::" ");
        if Rec.Get(TableID, FieldNo) then;
        CurrPage.Update(false);
    end;
}
