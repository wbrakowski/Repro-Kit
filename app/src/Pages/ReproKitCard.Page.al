namespace ReproKit;

using Microsoft.Utilities;
using System.Utilities;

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
                field("Include Inventory"; Rec."Include Inventory")
                {
                    Editable = IsLocalKit;
                }
                field("Include Open Entries"; Rec."Include Open Entries")
                {
                    Editable = IsLocalKit;
                }
                // The visibility of a field is only evaluated when the page opens, the one of a group follows the record.
                group(LocalKitFile)
                {
                    ShowCaption = false;
                    Visible = IsLocalKit;

                    field("Anonymize on Export"; Rec."Anonymize on Export")
                    {
                        trigger OnValidate()
                        begin
                            ConfirmRealData();
                        end;
                    }
                }
                group(ImportedKitFile)
                {
                    ShowCaption = false;
                    Visible = IsImportedKit;

                    field(Anonymized; Rec.Anonymized)
                    {
                    }
                }
            }
            // The web client only opens the first groups of a card. The switches and the table list have to be visible without a click.
            part(Tables; "Repro Kit Tables")
            {
                SubPageLink = "Kit Code" = field("Code");
            }
            group(Company)
            {
                Caption = 'Company';

                field("Company Name"; Rec."Company Name")
                {
                    Importance = Promoted;
                }
                field(Keep; Rec.Keep)
                {
                }
                field("Delete After"; Rec."Delete After")
                {
                }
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
                Enabled = IsLocalKit;

                trigger OnAction()
                var
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    ReproKitMgt.Collect(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(CreateCompany)
            {
                Caption = 'Create Company';
                ToolTip = 'Creates a new company and copies the records of the kit into it.';
                Image = Copy;
                Enabled = CanCreateCompany;

                trigger OnAction()
                var
                    ConfirmManagement: Codeunit "Confirm Management";
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    if not ConfirmManagement.GetResponseOrDefault(StrSubstNo(CreateCompanyQst, Rec.Code), false) then
                        exit;
                    ReproKitMgt.CreateCompany(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(ExportToFile)
            {
                Caption = 'Export to File';
                ToolTip = 'Collects the records the kit needs and downloads them as a kit file that can be imported in another environment.';
                Image = Export;
                Enabled = IsLocalKit;

                trigger OnAction()
                var
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    ReproKitMgt.ExportToFile(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(PersonalFields)
            {
                Caption = 'Personal Fields';
                ToolTip = 'Shows which fields of the collected tables are replaced when the kit file is written, and lets you keep or replace single fields. Collect the kit first.';
                Image = Lock;
                Enabled = IsLocalKit;

                trigger OnAction()
                var
                    PersonalFields: Page "Repro Kit Personal Fields";
                begin
                    PersonalFields.SetKit(Rec);
                    PersonalFields.Run();
                end;
            }
            action(OpenCompany)
            {
                Caption = 'Open Company';
                ToolTip = 'Opens the company of the kit in the web client.';
                Image = Company;
                Enabled = HasCompany;

                trigger OnAction()
                begin
                    Rec.TestField("Company Name");
                    Hyperlink(GetUrl(ClientType::Web, Rec."Company Name"));
                end;
            }
            action(DeleteCompany)
            {
                Caption = 'Delete Company';
                ToolTip = 'Deletes the company of the kit with all its data.';
                Image = Delete;
                Enabled = HasCompany;

                trigger OnAction()
                var
                    ConfirmManagement: Codeunit "Confirm Management";
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    Rec.TestField("Company Name");
                    if not ConfirmManagement.GetResponseOrDefault(StrSubstNo(DeleteCompanyQst, Rec."Company Name"), false) then
                        exit;
                    if not ConfirmManagement.GetResponseOrDefault(StrSubstNo(DeleteCompanyAgainQst, Rec."Company Name"), false) then
                        exit;
                    ReproKitMgt.DeleteCompany(Rec);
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
            actionref(CreateCompany_Promoted; CreateCompany)
            {
            }
            actionref(ExportToFile_Promoted; ExportToFile)
            {
            }
            actionref(PersonalFields_Promoted; PersonalFields)
            {
            }
            actionref(OpenCompany_Promoted; OpenCompany)
            {
            }
            actionref(DeleteCompany_Promoted; DeleteCompany)
            {
            }
        }
    }

    var
        IsLocalKit: Boolean;
        IsImportedKit: Boolean;
        HasCompany: Boolean;
        CanCreateCompany: Boolean;
        CreateCompanyQst: Label 'Create a company for the kit %1 and copy the records into it?', Comment = '%1=kit code';
        DeleteCompanyQst: Label 'Delete the company %1 with all its data?', Comment = '%1=company name';
        DeleteCompanyAgainQst: Label 'The company %1 and all its data will be lost. Do you really want to delete it?', Comment = '%1=company name';
        NoListPageErr: Label 'There is no list page for the table %1.', Comment = '%1=table caption';
        RealDataQst: Label 'The kit file will then contain the real names, addresses, e-mail addresses, phone numbers, bank data and user names of this environment. Only do this when the data may leave the environment. Do you want to switch the anonymization off for this kit?';

    trigger OnAfterGetCurrRecord()
    begin
        IsLocalKit := Rec.Origin <> Rec.Origin::Imported;
        IsImportedKit := not IsLocalKit;
        HasCompany := not IsNullGuid(Rec."Company Id");
        CanCreateCompany := IsLocalKit and not HasCompany;
    end;

    local procedure ConfirmRealData()
    var
        ConfirmManagement: Codeunit "Confirm Management";
    begin
        if Rec."Anonymize on Export" then
            exit;
        if not ConfirmManagement.GetResponseOrDefault(RealDataQst, false) then
            Rec."Anonymize on Export" := true;
    end;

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
