namespace ReproKit;

using System.Reflection;

table 98500 "Repro Kit"
{
    Caption = 'Repro Kit';
    DataClassification = CustomerContent;
    DataPerCompany = false;
    LookupPageId = "Repro Kits";
    DrillDownPageId = "Repro Kits";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Code';
            ToolTip = 'Specifies the code of the kit. The company created for the kit is named REPRO- plus this code.';
            NotBlank = true;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description';
            ToolTip = 'Specifies what the kit reproduces.';
        }
        field(3; "Source Company Name"; Text[30])
        {
            Caption = 'Source Company Name';
            ToolTip = 'Specifies the company the data of the kit comes from.';
            Editable = false;
        }
        field(4; "Root Table ID"; Integer)
        {
            Caption = 'Root Table ID';
            ToolTip = 'Specifies the table of the record that the kit starts from.';
            TableRelation = AllObjWithCaption."Object ID" where("Object Type" = const(Table));

            trigger OnValidate()
            begin
                UpdateRootTableCaption();
            end;
        }
        field(5; "Root Table Caption"; Text[250])
        {
            Caption = 'Root Table Caption';
            ToolTip = 'Specifies the caption of the table of the record that the kit starts from.';
            Editable = false;
        }
        field(6; "Root Filter"; Text[2048])
        {
            Caption = 'Root Filter';
            ToolTip = 'Specifies the filter that selects the records the kit starts from. At most 50 records are allowed.';
        }
        field(7; Status; Enum "Repro Kit Status")
        {
            Caption = 'Status';
            ToolTip = 'Specifies how far the kit has come.';
            Editable = false;
            InitValue = New;

            trigger OnValidate()
            begin
                TestField(Status);
            end;
        }
        field(8; "Company Name"; Text[30])
        {
            Caption = 'Company Name';
            ToolTip = 'Specifies the name of the company created for the kit.';
            Editable = false;
        }
        field(9; "Company Id"; Guid)
        {
            Caption = 'Company Id';
            ToolTip = 'Specifies the id of the company created for the kit. It is cleared when the company is deleted.';
            Editable = false;
        }
        field(10; "Kit Id"; Guid)
        {
            Caption = 'Kit Id';
            ToolTip = 'Specifies the id that links the kit to the marker record inside its company.';
            Editable = false;
        }
        field(11; "No. of Tables"; Integer)
        {
            Caption = 'No. of Tables';
            ToolTip = 'Specifies how many tables the kit contains records of.';
            Editable = false;
        }
        field(12; "No. of Records"; Integer)
        {
            Caption = 'No. of Records';
            ToolTip = 'Specifies how many records the kit contains.';
            Editable = false;
        }
        field(13; Keep; Boolean)
        {
            Caption = 'Keep';
            ToolTip = 'Specifies that the company of the kit is not deleted when expired companies are deleted.';
        }
        field(14; "Delete After"; Date)
        {
            Caption = 'Delete After';
            ToolTip = 'Specifies the date after which the company of the kit may be deleted as an expired company.';
        }
        field(15; "Created At"; DateTime)
        {
            Caption = 'Created At';
            ToolTip = 'Specifies when the kit was created.';
            Editable = false;
        }
        field(16; "Created By"; Code[50])
        {
            Caption = 'Created By';
            ToolTip = 'Specifies who created the kit.';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(17; "Small Table Limit"; Integer)
        {
            Caption = 'Small Table Limit';
            ToolTip = 'Specifies up to how many records a table is copied completely.';
            InitValue = 2000;
            MinValue = 0;
        }
        field(18; Origin; Enum "Repro Kit Origin")
        {
            Caption = 'Origin';
            ToolTip = 'Specifies whether the kit was collected in this environment or imported from a kit file.';
            Editable = false;
            InitValue = Collected;

            trigger OnValidate()
            begin
                TestField(Origin);
            end;
        }
        field(19; "Source Environment"; Text[250])
        {
            Caption = 'Source Environment';
            ToolTip = 'Specifies the environment an imported kit file was created in.';
            Editable = false;
        }
        field(20; "Anonymize on Export"; Boolean)
        {
            Caption = 'Anonymize on Export';
            ToolTip = 'Specifies that names, street addresses, e-mail addresses, phone numbers, bank data, identity numbers and user names are replaced when the kit file is written, and that BLOB fields are left empty. Post code, city and country stay as they are. The same value gets the same replacement in every table. A company created in this environment is not affected.';
            InitValue = true;
        }
        field(21; Anonymized; Boolean)
        {
            Caption = 'Anonymized';
            ToolTip = 'Specifies that the kit file this kit was imported from was written with replaced personal data.';
            Editable = false;
        }
        field(22; "Include Inventory"; Boolean)
        {
            Caption = 'Include Inventory';
            ToolTip = 'Specifies that the kit takes the item ledger, value, item application and warehouse entries of the items it uses, so that these items have their inventory and their cost in the new company. Other items get no entries.';
        }
        field(23; "Include Open Entries"; Boolean)
        {
            Caption = 'Include Open Entries';
            ToolTip = 'Specifies that the kit takes the open ledger entries of the customers and vendors it uses together with their detailed entries, so that these customers and vendors have their balance in the new company. Closed entries are not taken. Of the G/L entries only the last one is taken, because the number of the next entry depends on it.';
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Code", Description, Status)
        {
        }
        fieldgroup(Brick; "Code", Description, Status)
        {
        }
    }

    var
        CompanyExistsErr: Label 'The company %1 still exists. Delete it before you delete the kit.', Comment = '%1=company name';

    trigger OnInsert()
    begin
        "Kit Id" := CreateGuid();
        "Created At" := CurrentDateTime();
        "Created By" := CopyStr(UserId(), 1, MaxStrLen("Created By"));
        "Source Company Name" := CopyStr(CompanyName(), 1, MaxStrLen("Source Company Name"));
    end;

    trigger OnDelete()
    var
        ReproKitTable: Record "Repro Kit Table";
    begin
        if not IsNullGuid("Company Id") then
            Error(CompanyExistsErr, "Company Name");
        ReproKitTable.SetRange("Kit Code", Code);
        ReproKitTable.DeleteAll(false);
    end;

    local procedure UpdateRootTableCaption()
    var
        AllObjWithCaption: Record AllObjWithCaption;
    begin
        "Root Table Caption" := '';
        if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Table, "Root Table ID") then
            "Root Table Caption" := CopyStr(AllObjWithCaption."Object Caption", 1, MaxStrLen("Root Table Caption"));
    end;
}
