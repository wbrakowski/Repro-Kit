namespace ReproKit;

using System.Utilities;

page 98511 "Repro Kits"
{
    Caption = 'Repro Kits';
    ApplicationArea = All;
    UsageCategory = Lists;
    PageType = List;
    SourceTable = "Repro Kit";
    CardPageId = "Repro Kit Card";
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Kits)
            {
                field("Code"; Rec."Code")
                {
                }
                field(Description; Rec.Description)
                {
                }
                field(Status; Rec.Status)
                {
                }
                field("Root Table Caption"; Rec."Root Table Caption")
                {
                }
                field("No. of Tables"; Rec."No. of Tables")
                {
                }
                field("No. of Records"; Rec."No. of Records")
                {
                }
                field("Company Name"; Rec."Company Name")
                {
                }
                field(Keep; Rec.Keep)
                {
                }
                field("Delete After"; Rec."Delete After")
                {
                }
                field("Anonymize on Export"; AnonymizeOnExport)
                {
                    Caption = 'Anonymize on Export';
                    ToolTip = 'Specifies that personal data is replaced when the kit file is written. An imported kit cannot be exported, so it never shows Yes here. Its column Anonymized says whether its file was anonymized.';
                }
                field(Anonymized; Rec.Anonymized)
                {
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(NewKit)
            {
                Caption = 'New Kit';
                ToolTip = 'Creates a new kit.';
                Image = New;
                RunObject = page "Repro Kit Card";
                RunPageMode = Create;
            }
            action(CollectAndPreview)
            {
                Caption = 'Collect and Preview';
                ToolTip = 'Collects the records the kit needs and shows which tables they belong to. Nothing is copied.';
                Image = Calculate;
                Enabled = IsLocalKit;

                trigger OnAction()
                var
                    ReproKitTable: Record "Repro Kit Table";
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    ReproKitMgt.Collect(Rec);
                    ReproKitTable.SetRange("Kit Code", Rec.Code);
                    Page.Run(Page::"Repro Kit Tables", ReproKitTable);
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
            action(ImportFromFile)
            {
                Caption = 'Import from File';
                ToolTip = 'Reads a kit file, checks it against this environment and imports it into a new company.';
                Image = Import;

                trigger OnAction()
                var
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    ReproKitMgt.ImportFromFile();
                    CurrPage.Update(false);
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
            action(DeleteExpired)
            {
                Caption = 'Delete Expired Companies';
                ToolTip = 'Deletes the companies of all kits that are past their delete date and not marked to keep.';
                Image = DeleteExpiredComponents;

                trigger OnAction()
                var
                    ConfirmManagement: Codeunit "Confirm Management";
                    ReproKitMgt: Codeunit "Repro Kit Mgt.";
                begin
                    if not ConfirmManagement.GetResponseOrDefault(DeleteExpiredQst, false) then
                        exit;
                    Message(ExpiredDeletedMsg, ReproKitMgt.DeleteExpired());
                    CurrPage.Update(false);
                end;
            }
            action(ShowLog)
            {
                Caption = 'Show Log';
                ToolTip = 'Shows the steps of the last collection. The last entry shows where a collection stopped.';
                Image = Log;
                RunObject = page "Repro Kit Log";
            }
        }
        area(Promoted)
        {
            actionref(NewKit_Promoted; NewKit)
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
            actionref(ImportFromFile_Promoted; ImportFromFile)
            {
            }
            actionref(OpenCompany_Promoted; OpenCompany)
            {
            }
            actionref(DeleteCompany_Promoted; DeleteCompany)
            {
            }
            actionref(ShowLog_Promoted; ShowLog)
            {
            }
        }
    }

    var
        IsLocalKit: Boolean;
        HasCompany: Boolean;
        CanCreateCompany: Boolean;
        AnonymizeOnExport: Boolean;
        CreateCompanyQst: Label 'Create a company for the kit %1 and copy the records into it?', Comment = '%1=kit code';
        DeleteCompanyQst: Label 'Delete the company %1 with all its data?', Comment = '%1=company name';
        DeleteCompanyAgainQst: Label 'The company %1 and all its data will be lost. Do you really want to delete it?', Comment = '%1=company name';
        DeleteExpiredQst: Label 'Delete the companies of all expired kits?';
        ExpiredDeletedMsg: Label '%1 companies were deleted.', Comment = '%1=number of companies';

    trigger OnAfterGetRecord()
    begin
        AnonymizeOnExport := Rec."Anonymize on Export" and (Rec.Origin <> Rec.Origin::Imported);
    end;

    trigger OnAfterGetCurrRecord()
    begin
        IsLocalKit := Rec.Origin <> Rec.Origin::Imported;
        HasCompany := not IsNullGuid(Rec."Company Id");
        CanCreateCompany := IsLocalKit and not HasCompany;
    end;
}
