namespace ReproKit;

using System.Reflection;

table 98539 "Repro Kit Field Rule"
{
    Caption = 'Repro Kit Field Rule';
    DataClassification = SystemMetadata;
    DataPerCompany = false;

    fields
    {
        field(1; "Table ID"; Integer)
        {
            Caption = 'Table ID';
            ToolTip = 'Specifies the table of the field.';
            TableRelation = AllObjWithCaption."Object ID" where("Object Type" = const(Table));
        }
        field(2; "Field No."; Integer)
        {
            Caption = 'Field No.';
            ToolTip = 'Specifies the field the rule is for.';
        }
        field(3; Action; Enum "Repro Kit Field Action")
        {
            Caption = 'Action';
            ToolTip = 'Specifies whether the values of the field are replaced or kept when a kit file is written.';
            InitValue = Replace;

            trigger OnValidate()
            begin
                TestField(Action);
            end;
        }
        field(4; "Table Caption"; Text[249])
        {
            Caption = 'Table Caption';
            ToolTip = 'Specifies the caption of the table.';
            FieldClass = FlowField;
            CalcFormula = lookup(AllObjWithCaption."Object Caption" where("Object Type" = const(Table), "Object ID" = field("Table ID")));
            Editable = false;
        }
        field(5; "Field Caption"; Text[80])
        {
            Caption = 'Field Caption';
            ToolTip = 'Specifies the caption of the field.';
            FieldClass = FlowField;
            CalcFormula = lookup(Field."Field Caption" where(TableNo = field("Table ID"), "No." = field("Field No.")));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Table ID", "Field No.")
        {
            Clustered = true;
        }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "Table ID", "Field No.", Action)
        {
        }
        fieldgroup(Brick; "Table ID", "Field No.", Action)
        {
        }
    }
}
