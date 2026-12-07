namespace ReproKit;

using Microsoft.Purchases.Payables;
using Microsoft.Sales.Receivables;
using System.Reflection;

codeunit 98542 "Repro Kit Field Classifier"
{
    var
        NameCharactersTok: Label 'abcdefghijklmnopqrstuvwxyz0123456789', Locked = true;
        EMailWordsTok: Label 'email', Locked = true;
        PhoneWordsTok: Label 'phone,fax,mobile,telex', Locked = true;
        BankWordsTok: Label 'iban,bankaccountno,bankbranchno,giro', Locked = true;
        IdentityWordsTok: Label 'registrationno,registrationnumber,socialsecurityno,taxid', Locked = true;
        AddressWordsTok: Label 'address', Locked = true;
        NameWordsTok: Label 'name,contact,representative', Locked = true;
        PartyWordsTok: Label 'customer,vendor,contact,employee,person,user,billto,sellto,shipto,payto,buyfrom', Locked = true;
        ReferenceEndingsTok: Label 'no,code,id,type', Locked = true;
        TechnicalWordsTok: Label 'filename,folder,workspace,package,layout,template', Locked = true;
        NotAllowedErr: Label 'The field %1 of the table %2 cannot be replaced. Only Text and Code fields outside the primary key and without a table relation are allowed.', Comment = '%1=field number, %2=table number';

    // Every Text and Code field of the kit's tables that could be replaced, with what happens to it.
    procedure GetKitFields(KitCode: Code[20]; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        ReproKitTable: Record "Repro Kit Table";
    begin
        TempPersonalField.Reset();
        TempPersonalField.DeleteAll();
        ReproKitTable.SetRange("Kit Code", KitCode);
        ReproKitTable.SetFilter(Reason, '<>%1', ReproKitTable.Reason::Skipped);
        ReproKitTable.SetLoadFields("Table ID");
        if ReproKitTable.FindSet() then
            repeat
                GetFields(ReproKitTable."Table ID", TempPersonalField);
            until ReproKitTable.Next() = 0;
    end;

    procedure GetFields(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    begin
        TempPersonalField.Reset();
        AddCandidates(TableID, TempPersonalField);
        ApplyNameRule(TableID, TempPersonalField);
        ApplyBuiltInRules(TableID, TempPersonalField);
        ApplyRules(TableID, TempPersonalField);
        TempPersonalField.Reset();
    end;

    procedure GetReplacedFields(TableID: Integer; var Categories: Dictionary of [Integer, Integer])
    var
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        Clear(Categories);
        GetFields(TableID, TempPersonalField);
        TempPersonalField.SetRange(Action, TempPersonalField.Action::Replace);
        if TempPersonalField.FindSet() then
            repeat
                Categories.Add(TempPersonalField."Field No.", TempPersonalField.Category.AsInteger());
            until TempPersonalField.Next() = 0;
    end;

    // A rule is only stored when it differs from what the field name says.
    procedure SetAction(TableID: Integer; FieldNo: Integer; NewAction: Enum "Repro Kit Field Action")
    var
        FieldRule: Record "Repro Kit Field Rule";
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        if FieldRule.Get(TableID, FieldNo) then
            FieldRule.Delete(false);
        GetFields(TableID, TempPersonalField);
        if not TempPersonalField.Get(TableID, FieldNo) then
            Error(NotAllowedErr, FieldNo, TableID);
        if (TempPersonalField.Action = NewAction) or (NewAction = NewAction::" ") then
            exit;
        if (TempPersonalField.Action = TempPersonalField.Action::" ") and (NewAction = NewAction::Keep) then
            exit;
        FieldRule.Init();
        FieldRule."Table ID" := TableID;
        FieldRule."Field No." := FieldNo;
        FieldRule.Action := NewAction;
        FieldRule.Insert(false);
    end;

    local procedure AddCandidates(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        Field: Record Field;
        ReferenceFields: List of [Integer];
        TableCaption: Text;
    begin
        Field.SetRange(TableNo, TableID);
        Field.SetFilter("No.", '<%1', 2000000000);
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetRange(Enabled, true);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        Field.SetFilter(Type, '%1|%2', Field.Type::Text, Field.Type::Code);
        if not Field.FindSet() then
            exit;
        GetReferenceFields(TableID, ReferenceFields);
        TableCaption := GetTableCaption(TableID);
        repeat
            if IsCandidate(Field, ReferenceFields) then begin
                TempPersonalField.Init();
                TempPersonalField."Table ID" := TableID;
                TempPersonalField."Field No." := Field."No.";
                TempPersonalField."Table Caption" := CopyStr(TableCaption, 1, MaxStrLen(TempPersonalField."Table Caption"));
                TempPersonalField."Field Name" := Field.FieldName;
                TempPersonalField."Field Caption" := Field."Field Caption";
                TempPersonalField.Category := GetCategory(Normalize(Field.FieldName));
                SetDefaultAction(TempPersonalField);
                TempPersonalField.Insert();
            end;
        until Field.Next() = 0;
    end;

    // A field that points to the key of another record keeps its value, otherwise the reference would break.
    local procedure IsCandidate(Field: Record Field; ReferenceFields: List of [Integer]): Boolean
    begin
        if Field.IsPartOfPrimaryKey then
            exit(false);
        if Field.RelationTableNo <> 0 then
            if IsKeyField(Field.RelationTableNo, Field.RelationFieldNo) then
                exit(false);
        exit(not ReferenceFields.Contains(Field."No."));
    end;

    // A relation to a field outside the key (the name of a customer) is no reference: both sides get the same replacement.
    local procedure GetReferenceFields(TableID: Integer; var ReferenceFields: List of [Integer])
    var
        TableRelationsMetadata: Record "Table Relations Metadata";
    begin
        TableRelationsMetadata.SetRange("Table ID", TableID);
        TableRelationsMetadata.SetLoadFields("Field No.", "Related Table ID", "Related Field No.");
        if TableRelationsMetadata.FindSet() then
            repeat
                if not ReferenceFields.Contains(TableRelationsMetadata."Field No.") then
                    if IsKeyField(TableRelationsMetadata."Related Table ID", TableRelationsMetadata."Related Field No.") then
                        ReferenceFields.Add(TableRelationsMetadata."Field No.");
            until TableRelationsMetadata.Next() = 0;
    end;

    local procedure IsKeyField(TableID: Integer; FieldNo: Integer): Boolean
    var
        Field: Record Field;
    begin
        if FieldNo = 0 then
            exit(true);
        if not Field.Get(TableID, FieldNo) then
            exit(true);
        exit(Field.IsPartOfPrimaryKey);
    end;

    local procedure GetTableCaption(TableID: Integer): Text
    var
        AllObjWithCaption: Record AllObjWithCaption;
    begin
        if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Table, TableID) then
            exit(AllObjWithCaption."Object Caption");
    end;

    // Blanks, punctuation and case do not count, so affixes of other apps do not matter.
    local procedure Normalize(FieldName: Text): Text
    begin
        FieldName := LowerCase(FieldName);
        exit(DelChr(FieldName, '=', DelChr(FieldName, '=', NameCharactersTok)));
    end;

    local procedure GetCategory(FieldName: Text) Category: Enum "Repro Kit Field Category"
    begin
        if ContainsAny(FieldName, TechnicalWordsTok) then
            exit;
        Category := GetNumberCategory(FieldName);
        if Category <> Category::" " then
            exit;
        if EndsWithAny(FieldName, ReferenceEndingsTok) then
            exit;
        if ContainsAny(FieldName, AddressWordsTok) then
            exit(Category::Address);
        if ContainsAny(FieldName, NameWordsTok) then
            exit(Category::Name);
    end;

    local procedure GetNumberCategory(FieldName: Text) Category: Enum "Repro Kit Field Category"
    begin
        if ContainsAny(FieldName, EMailWordsTok) then
            exit(Category::"E-Mail");
        if ContainsAny(FieldName, PhoneWordsTok) then
            exit(Category::Phone);
        if ContainsAny(FieldName, BankWordsTok) then
            exit(Category::Bank);
        if ContainsAny(FieldName, IdentityWordsTok) then
            exit(Category::"Identity Number");
    end;

    local procedure ContainsAny(FieldName: Text; Words: Text): Boolean
    var
        Word: Text;
    begin
        foreach Word in Words.Split(',') do
            if FieldName.Contains(Word) then
                exit(true);
    end;

    local procedure EndsWithAny(FieldName: Text; Endings: Text): Boolean
    var
        Ending: Text;
    begin
        foreach Ending in Endings.Split(',') do
            if FieldName.EndsWith(Ending) then
                exit(true);
    end;

    // "Name" alone says nothing: it only counts next to an address, e-mail, phone, bank or identity field, or with a word like customer in it.
    local procedure ApplyNameRule(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        PlainNameFields: List of [Integer];
        FieldNo: Integer;
    begin
        TempPersonalField.SetRange("Table ID", TableID);
        TempPersonalField.SetRange(Category, TempPersonalField.Category::"E-Mail", TempPersonalField.Category::Address);
        if not TempPersonalField.IsEmpty() then
            exit;
        TempPersonalField.SetRange(Category, TempPersonalField.Category::Name);
        if TempPersonalField.FindSet() then
            repeat
                if not ContainsAny(Normalize(TempPersonalField."Field Name"), PartyWordsTok) then
                    PlainNameFields.Add(TempPersonalField."Field No.");
            until TempPersonalField.Next() = 0;
        TempPersonalField.Reset();
        foreach FieldNo in PlainNameFields do begin
            TempPersonalField.Get(TableID, FieldNo);
            TempPersonalField.Category := TempPersonalField.Category::" ";
            SetDefaultAction(TempPersonalField);
            TempPersonalField.Modify();
        end;
    end;

    // The description of a payment usually carries the name of the customer or vendor.
    local procedure ApplyBuiltInRules(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        VendorLedgerEntry: Record "Vendor Ledger Entry";
    begin
        case TableID of
            Database::"Cust. Ledger Entry":
                ApplyRule(TableID, CustLedgerEntry.FieldNo(Description), "Repro Kit Field Action"::Replace, TempPersonalField);
            Database::"Vendor Ledger Entry":
                ApplyRule(TableID, VendorLedgerEntry.FieldNo(Description), "Repro Kit Field Action"::Replace, TempPersonalField);
        end;
    end;

    local procedure ApplyRules(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        FieldRule: Record "Repro Kit Field Rule";
    begin
        FieldRule.SetRange("Table ID", TableID);
        if FieldRule.FindSet() then
            repeat
                ApplyRule(TableID, FieldRule."Field No.", FieldRule.Action, TempPersonalField);
            until FieldRule.Next() = 0;
    end;

    local procedure ApplyRule(TableID: Integer; FieldNo: Integer; RuleAction: Enum "Repro Kit Field Action"; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    begin
        TempPersonalField.Reset();
        if not TempPersonalField.Get(TableID, FieldNo) then
            exit;
        TempPersonalField.Action := RuleAction;
        if (RuleAction = RuleAction::Replace) and (TempPersonalField.Category = TempPersonalField.Category::" ") then
            TempPersonalField.Category := TempPersonalField.Category::Rule;
        TempPersonalField.Modify();
    end;

    local procedure SetDefaultAction(var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    begin
        TempPersonalField.Action := TempPersonalField.Action::" ";
        if TempPersonalField.Category <> TempPersonalField.Category::" " then
            TempPersonalField.Action := TempPersonalField.Action::Replace;
    end;
}
