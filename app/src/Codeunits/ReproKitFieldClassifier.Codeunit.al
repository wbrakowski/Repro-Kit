namespace ReproKit;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Purchases.Payables;
using Microsoft.Sales.Receivables;
using System.Reflection;
using System.Security.AccessControl;

codeunit 98542 "Repro Kit Field Classifier"
{
    Access = Internal;

    var
        TempRelation: Record "Table Relations Metadata" temporary;
        LoadedTables: List of [Integer];
        KeyFields: Dictionary of [Text, Boolean];
        UserFields: Dictionary of [Text, Boolean];
        NameCharactersTok: Label 'abcdefghijklmnopqrstuvwxyz0123456789', Locked = true;
        EMailWordsTok: Label 'email', Locked = true;
        PhoneWordsTok: Label 'phone,fax,mobile,telex', Locked = true;
        BankWordsTok: Label 'iban,bankaccountno,bankbranchno,giro', Locked = true;
        IdentityWordsTok: Label 'registrationno,registrationnumber,socialsecurityno,taxid', Locked = true;
        AddressWordsTok: Label 'address', Locked = true;
        NameWordsTok: Label 'name,contact,representative', Locked = true;
        PartyWordsTok: Label 'customer,vendor,contact,employee,person,user,billto,sellto,shipto,payto,buyfrom', Locked = true;
        UserWordsTok: Label 'userid,username', Locked = true;
        ReferenceEndingsTok: Label 'no,code,id,type', Locked = true;
        TechnicalWordsTok: Label 'filename,folder,workspace,package,layout,template', Locked = true;
        CacheKeyTok: Label '%1/%2', Locked = true;
        NotAllowedErr: Label 'The field %1 of the table %2 cannot be replaced. Only Text, Code and BLOB fields outside the primary key and without a table relation are allowed.', Comment = '%1=field number, %2=table number';
        LinkedUserFieldErr: Label 'The field %1 of the table %2 holds a user name that is part of a key or points to one. These fields are replaced together in every table so that the records still fit together. They cannot be changed one by one.', Comment = '%1=field number, %2=table number';

    // Every field of the kit's tables that could be replaced, with what happens to it.
    procedure GetKitFields(KitCode: Code[20]; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        ReproKitTable: Record "Repro Kit Table";
    begin
        TempPersonalField.Reset();
        TempPersonalField.DeleteAll(false);
        ReproKitTable.SetRange("Kit Code", KitCode);
        ReproKitTable.SetFilter(Reason, '<>%1', ReproKitTable.Reason::Skipped);
        ReproKitTable.SetLoadFields("Table ID");
        if ReproKitTable.FindSet() then
            repeat
                GetFields(ReproKitTable."Table ID", TempPersonalField);
            until ReproKitTable.Next() = 0;
    end;

    procedure GetFields(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        LinkedUserFields: List of [Integer];
    begin
        GetFields(TableID, TempPersonalField, LinkedUserFields);
    end;

    local procedure GetFields(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary; var LinkedUserFields: List of [Integer])
    begin
        TempPersonalField.Reset();
        TempPersonalField.SetRange("Table ID", TableID);
        TempPersonalField.DeleteAll(false);
        TempPersonalField.Reset();
        AddCandidates(TableID, TempPersonalField, LinkedUserFields);
        ApplyNameRule(TableID, TempPersonalField);
        ApplyBuiltInRules(TableID, TempPersonalField);
        ApplyRules(TableID, LinkedUserFields, TempPersonalField);
        TempPersonalField.Reset();
    end;

    // Kept fields are personal fields that a rule leaves as they are. The file has to name them.
    procedure GetReplacedFields(TableID: Integer; var Categories: Dictionary of [Integer, Integer]; var KeptFields: List of [Integer])
    var
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        Clear(Categories);
        Clear(KeptFields);
        GetFields(TableID, TempPersonalField);
        TempPersonalField.SetFilter(Action, '<>%1', TempPersonalField.Action::" ");
        if TempPersonalField.FindSet() then
            repeat
                if TempPersonalField.Action = TempPersonalField.Action::Replace then
                    Categories.Add(TempPersonalField."Field No.", TempPersonalField.Category.AsInteger())
                else
                    KeptFields.Add(TempPersonalField."Field No.");
            until TempPersonalField.Next() = 0;
    end;

    // A rule is only stored when it differs from what the field name says.
    procedure SetAction(TableID: Integer; FieldNo: Integer; NewAction: Enum "Repro Kit Field Action")
    var
        FieldRule: Record "Repro Kit Field Rule";
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
        LinkedUserFields: List of [Integer];
    begin
        if FieldRule.Get(TableID, FieldNo) then
            FieldRule.Delete(false);
        GetFields(TableID, TempPersonalField, LinkedUserFields);
        if not TempPersonalField.Get(TableID, FieldNo) then
            Error(NotAllowedErr, FieldNo, TableID);
        if LinkedUserFields.Contains(FieldNo) then
            Error(LinkedUserFieldErr, FieldNo, TableID);
        if IsDefault(TempPersonalField.Action, NewAction) then
            exit;
        FieldRule.Init();
        FieldRule."Table ID" := TableID;
        FieldRule."Field No." := FieldNo;
        FieldRule.Action := NewAction;
        FieldRule.Insert(false);
    end;

    local procedure IsDefault(DefaultAction: Enum "Repro Kit Field Action"; NewAction: Enum "Repro Kit Field Action"): Boolean
    begin
        if (DefaultAction = NewAction) or (NewAction = NewAction::" ") then
            exit(true);
        exit((DefaultAction = DefaultAction::" ") and (NewAction = NewAction::Keep));
    end;

    local procedure AddCandidates(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary; var LinkedUserFields: List of [Integer])
    var
        Field: Record Field;
        ReferenceFields: List of [Integer];
        TableCaption: Text;
    begin
        Clear(LinkedUserFields);
        Field.SetRange(TableNo, TableID);
        Field.SetFilter("No.", '<%1', 2000000000);
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetRange(Enabled, true);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        Field.SetFilter(Type, '%1|%2|%3', Field.Type::Text, Field.Type::Code, Field.Type::BLOB);
        if not Field.FindSet() then
            exit;
        GetReferenceFields(TableID, ReferenceFields);
        TableCaption := GetTableCaption(TableID);
        repeat
            AddCandidate(Field, TableCaption, ReferenceFields, TempPersonalField, LinkedUserFields);
        until Field.Next() = 0;
    end;

    // A user name is replaced in keys and references as well: the same name gets the same replacement everywhere, so the records still fit together.
    local procedure AddCandidate(Field: Record Field; TableCaption: Text; ReferenceFields: List of [Integer]; var TempPersonalField: Record "Repro Kit Personal Field" temporary; var LinkedUserFields: List of [Integer])
    var
        HoldsUserName: Boolean;
    begin
        HoldsUserName := IsUserField(Field.TableNo, Field."No.");
        if not IsCandidate(Field, ReferenceFields) then begin
            if not HoldsUserName then
                exit;
            LinkedUserFields.Add(Field."No.");
        end;
        TempPersonalField.Init();
        TempPersonalField."Table ID" := Field.TableNo;
        TempPersonalField."Field No." := Field."No.";
        TempPersonalField."Table Caption" := CopyStr(TableCaption, 1, MaxStrLen(TempPersonalField."Table Caption"));
        TempPersonalField."Field Name" := Field.FieldName;
        TempPersonalField."Field Caption" := Field."Field Caption";
        TempPersonalField.Category := GetCategory(Field, HoldsUserName);
        SetDefaultAction(TempPersonalField);
        TempPersonalField.Insert(false);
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
    begin
        LoadRelations(TableID);
        TempRelation.Reset();
        TempRelation.SetRange("Table ID", TableID);
        if TempRelation.FindSet() then
            repeat
                if not ReferenceFields.Contains(TempRelation."Field No.") then
                    if IsKeyField(TempRelation."Related Table ID", TempRelation."Related Field No.") then
                        ReferenceFields.Add(TempRelation."Field No.");
            until TempRelation.Next() = 0;
    end;

    local procedure LoadRelations(TableID: Integer)
    var
        TableRelationsMetadata: Record "Table Relations Metadata";
    begin
        if LoadedTables.Contains(TableID) then
            exit;
        LoadedTables.Add(TableID);
        TableRelationsMetadata.SetRange("Table ID", TableID);
        if TableRelationsMetadata.FindSet() then
            repeat
                TempRelation := TableRelationsMetadata;
                TempRelation.Insert(false);
            until TableRelationsMetadata.Next() = 0;
    end;

    local procedure IsKeyField(TableID: Integer; FieldNo: Integer) Result: Boolean
    var
        Field: Record Field;
        CacheKey: Text;
    begin
        if FieldNo = 0 then
            exit(true);
        // The user table is never part of a kit, so a field that points to it is no reference that has to stay.
        if TableID = Database::User then
            exit(false);
        CacheKey := StrSubstNo(CacheKeyTok, TableID, FieldNo);
        if KeyFields.Get(CacheKey, Result) then
            exit;
        Result := true;
        if Field.Get(TableID, FieldNo) then
            Result := Field.IsPartOfPrimaryKey;
        KeyFields.Add(CacheKey, Result);
    end;

    // A field holds a user name when it points to the user table or to a field that holds a user name itself.
    // Without a relation the field name decides.
    local procedure IsUserField(TableID: Integer; FieldNo: Integer): Boolean
    var
        InProgress: List of [Text];
        Incomplete: Boolean;
    begin
        exit(IsUserField(TableID, FieldNo, InProgress, Incomplete));
    end;

    // The answer must not depend on the field the search starts with: a key and a field that points to it have to agree.
    local procedure IsUserField(TableID: Integer; FieldNo: Integer; var InProgress: List of [Text]; var Incomplete: Boolean) Result: Boolean
    var
        User: Record User;
        CacheKey: Text;
    begin
        if TableID = Database::User then
            exit(FieldNo = User.FieldNo("User Name"));
        CacheKey := StrSubstNo(CacheKeyTok, TableID, FieldNo);
        if UserFields.Get(CacheKey, Result) then
            exit;
        // Relations that point to each other in a circle: the field is already being checked further up.
        if InProgress.Contains(CacheKey) then begin
            Incomplete := true;
            exit(false);
        end;
        InProgress.Add(CacheKey);
        Result := PointsToUserName(TableID, FieldNo, InProgress, Incomplete);
        InProgress.Remove(CacheKey);
        // A "no" that was found after a circle was cut can be wrong for this field. It is only certain for the field the search started with.
        if Result or (InProgress.Count() = 0) or not Incomplete then
            UserFields.Add(CacheKey, Result);
    end;

    local procedure PointsToUserName(TableID: Integer; FieldNo: Integer; var InProgress: List of [Text]; var Incomplete: Boolean): Boolean
    var
        Field: Record Field;
        TargetTables: List of [Integer];
        TargetFields: List of [Integer];
        Index: Integer;
    begin
        if not GetTextField(TableID, FieldNo, Field) then
            exit(false);
        GetRelationTargets(Field, TargetTables, TargetFields);
        if TargetTables.Count() = 0 then
            exit(ContainsAny(Normalize(Field.FieldName), UserWordsTok));
        for Index := 1 to TargetTables.Count() do
            if IsUserField(TargetTables.Get(Index), TargetFields.Get(Index), InProgress, Incomplete) then
                exit(true);
    end;

    local procedure GetRelationTargets(Field: Record Field; var TargetTables: List of [Integer]; var TargetFields: List of [Integer])
    begin
        if Field.RelationTableNo <> 0 then begin
            TargetTables.Add(Field.RelationTableNo);
            TargetFields.Add(Field.RelationFieldNo);
        end;
        LoadRelations(Field.TableNo);
        TempRelation.Reset();
        TempRelation.SetRange("Table ID", Field.TableNo);
        TempRelation.SetRange("Field No.", Field."No.");
        if TempRelation.FindSet() then
            repeat
                TargetTables.Add(TempRelation."Related Table ID");
                TargetFields.Add(TempRelation."Related Field No.");
            until TempRelation.Next() = 0;
    end;

    local procedure GetTextField(TableID: Integer; FieldNo: Integer; var Field: Record Field): Boolean
    begin
        if FieldNo = 0 then
            FieldNo := GetFirstKeyField(TableID);
        if not Field.Get(TableID, FieldNo) then
            exit(false);
        exit(Field.Type in [Field.Type::Text, Field.Type::Code]);
    end;

    // A relation without a field points to the first field of the primary key. That need not be the key field with the lowest number.
    local procedure GetFirstKeyField(TableID: Integer): Integer
    var
        TableMetadata: Record "Table Metadata";
        RecRef: RecordRef;
    begin
        // A system table cannot be opened in the cloud.
        if TableID >= 2000000000 then
            exit(0);
        if not TableMetadata.Get(TableID) then
            exit(0);
        if TableMetadata.ObsoleteState = TableMetadata.ObsoleteState::Removed then
            exit(0);
        RecRef.Open(TableID);
        exit(RecRef.KeyIndex(1).FieldIndex(1).Number());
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

    // The content of a BLOB cannot be checked, so it counts as personal and is left out unless a rule keeps it.
    local procedure GetCategory(Field: Record Field; HoldsUserName: Boolean) Category: Enum "Repro Kit Field Category"
    begin
        if HoldsUserName then
            exit(Category::"User Name");
        if Field.Type = Field.Type::BLOB then
            exit(Category::Blob);
        exit(GetNameCategory(Normalize(Field.FieldName)));
    end;

    local procedure GetNameCategory(FieldName: Text) Category: Enum "Repro Kit Field Category"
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
        foreach FieldNo in PlainNameFields do
            if TempPersonalField.Get(TableID, FieldNo) then begin
                TempPersonalField.Category := TempPersonalField.Category::" ";
                SetDefaultAction(TempPersonalField);
                TempPersonalField.Modify(false);
            end;
    end;

    // The description of a payment usually carries the name of the customer or vendor, also in the G/L entry that comes with the open entries.
    local procedure ApplyBuiltInRules(TableID: Integer; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        GLEntry: Record "G/L Entry";
        VendorLedgerEntry: Record "Vendor Ledger Entry";
    begin
        case TableID of
            Database::"Cust. Ledger Entry":
                ApplyRule(TableID, CustLedgerEntry.FieldNo(Description), "Repro Kit Field Action"::Replace, TempPersonalField);
            Database::"Vendor Ledger Entry":
                ApplyRule(TableID, VendorLedgerEntry.FieldNo(Description), "Repro Kit Field Action"::Replace, TempPersonalField);
            Database::"G/L Entry":
                ApplyRule(TableID, GLEntry.FieldNo(Description), "Repro Kit Field Action"::Replace, TempPersonalField);
        end;
    end;

    local procedure ApplyRules(TableID: Integer; LinkedUserFields: List of [Integer]; var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    var
        FieldRule: Record "Repro Kit Field Rule";
    begin
        FieldRule.SetRange("Table ID", TableID);
        if FieldRule.FindSet() then
            repeat
                if not LinkedUserFields.Contains(FieldRule."Field No.") then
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
        TempPersonalField.Modify(false);
    end;

    local procedure SetDefaultAction(var TempPersonalField: Record "Repro Kit Personal Field" temporary)
    begin
        TempPersonalField.Action := TempPersonalField.Action::" ";
        if TempPersonalField.Category <> TempPersonalField.Category::" " then
            TempPersonalField.Action := TempPersonalField.Action::Replace;
    end;
}
