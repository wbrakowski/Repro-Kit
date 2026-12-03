namespace ReproKit;

using Microsoft.Utilities;

page 98512 "Repro Kit Card"
{
    Caption = 'Repro Kit';
    ApplicationArea = All;
    PageType = Card;
    SourceTable = "Repro Kit";
    UsageCategory = None;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("Code"; Rec."Code")
                {
                }
                field(Description; Rec.Description)
                {
                }
                field(Status; Rec.Status)
                {
                }
                field("Root Table ID"; Rec."Root Table ID")
                {
                }
                field("Root Table Caption"; Rec."Root Table Caption")
                {
                }
                field("Root Filter"; Rec."Root Filter")
                {
                    trigger OnAssistEdit()
                    begin
                        EditRootFilter();
                    end;
                }
                field("Small Table Limit"; Rec."Small Table Limit")
                {
                }
            }
            group(Company)
            {
                Caption = 'Company';

                field("Company Name"; Rec."Company Name")
                {
                }
                field(Keep; Rec.Keep)
                {
                }
                field("Delete After"; Rec."Delete After")
                {
                }
            }
            part(Tables; "Repro Kit Tables")
            {
                SubPageLink = "Kit Code" = field("Code");
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ChooseRecord)
            {
                Caption = 'Choose Record';
                ToolTip = 'Chooses the record the kit starts from in the list of the root table and sets the root filter to it. A filter already set in Root Filter, for example on the document type, narrows the list.';
                Image = SelectEntries;

                trigger OnAction()
                begin
                    ChooseRootRecord();
                end;
            }
            action(CollectAndPreview)
            {
                Caption = 'Collect and Preview';
                ToolTip = 'Collects the records the kit needs and shows which tables they belong to. Nothing is copied.';
                Image = Calculate;

                trigger OnAction()
                var
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    ReproKitMgt.Collect(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(ChooseRecord_Promoted; ChooseRecord)
            {
            }
            actionref(CollectAndPreview_Promoted; CollectAndPreview)
            {
            }
        }
    }

    var
        NoListPageErr: Label 'There is no list page for the table %1.', Comment = '%1=table caption';

    local procedure ChooseRootRecord()
    var
        PageManagement: Codeunit "Page Management";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        RootRef: RecordRef;
        RootRefVariant: Variant;
        ListPageID: Integer;
    begin
        Rec.TestField("Root Table ID");
        ListPageID := PageManagement.GetDefaultLookupPageID(Rec."Root Table ID");
        if ListPageID = 0 then
            Error(NoListPageErr, Rec."Root Table Caption");
        RootRef.Open(Rec."Root Table ID");
        if Rec."Root Filter" <> '' then
            RootRef.SetView(Rec."Root Filter");
        RootRefVariant := RootRef;
        if Page.RunModal(ListPageID, RootRefVariant) <> Action::LookupOK then
            exit;
        RootRef := RootRefVariant;
        ReproKitMgt.SetRootRecord(Rec, RootRef);
    end;

    local procedure EditRootFilter()
    var
        FilterPageBuilder: FilterPageBuilder;
    begin
        Rec.TestField("Root Table ID");
        FilterPageBuilder.AddTable(Rec."Root Table Caption", Rec."Root Table ID");
        if Rec."Root Filter" <> '' then
            FilterPageBuilder.SetView(Rec."Root Table Caption", Rec."Root Filter");
        if FilterPageBuilder.RunModal() then
            Rec."Root Filter" := CopyStr(FilterPageBuilder.GetView(Rec."Root Table Caption", false), 1, MaxStrLen(Rec."Root Filter"));
    end;
}
