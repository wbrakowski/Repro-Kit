namespace ReproKit;

using System.Reflection;

codeunit 98507 "Repro Kit Relation Reader"
{
    var
        TempRelation: Record "Table Relations Metadata" temporary;
        LogMgt: Codeunit "Repro Kit Log Mgt.";
        LoadedTables: Dictionary of [Integer, Boolean];
        LoadedChildren: Dictionary of [Integer, Boolean];
        PrimaryKeyFields: Dictionary of [Integer, List of [Integer]];
        SkippedTables: List of [Integer];

    procedure SetSkippedTables(TableIds: List of [Integer])
    begin
        SkippedTables := TableIds;
    end;

    procedure GetReferenceFields(TableID: Integer; var FieldNos: List of [Integer])
    var
        Relation: Record "Table Relations Metadata" temporary;
    begin
        Clear(FieldNos);
        LoadTable(TableID);
        Relation.Copy(TempRelation, true);
        Relation.Reset();
        Relation.SetRange("Table ID", TableID);
        Relation.SetRange("Condition No.", 1);
        if Relation.FindSet() then
            repeat
                if not FieldNos.Contains(Relation."Field No.") then
                    FieldNos.Add(Relation."Field No.");
            until Relation.Next() = 0;
    end;

    procedure GetChildRelations(ParentTableID: Integer; var ChildBuffer: Record "Table Relations Metadata" temporary)
    var
        Relation: Record "Table Relations Metadata" temporary;
        Seen: List of [Text];
        SeenKey: Text;
    begin
        LoadChildren(ParentTableID);
        ChildBuffer.Reset();
        ChildBuffer.DeleteAll();
        Relation.Copy(TempRelation, true);
        Relation.Reset();
        Relation.SetRange("Related Table ID", ParentTableID);
        Relation.SetRange("Condition No.", 1);
        if Relation.FindSet() then
            repeat
                SeenKey := StrSubstNo('%1/%2', Relation."Table ID", Relation."Field No.");
                if not Seen.Contains(SeenKey) then begin
                    Seen.Add(SeenKey);
                    ChildBuffer := Relation;
                    ChildBuffer.Insert();
                end;
            until Relation.Next() = 0;
    end;

    procedure GetActiveRelation(SourceRef: RecordRef; FieldNo: Integer; var RelatedTableID: Integer; var RelatedFieldNo: Integer): Boolean
    var
        Relation: Record "Table Relations Metadata" temporary;
        RelationNos: List of [Integer];
        RelationNo: Integer;
        Holds: Boolean;
    begin
        LoadTable(SourceRef.Number());
        Relation.Copy(TempRelation, true);
        Relation.Reset();
        Relation.SetRange("Table ID", SourceRef.Number());
        Relation.SetRange("Field No.", FieldNo);
        Relation.SetRange("Condition No.", 1);
        if Relation.FindSet() then
            repeat
                RelationNos.Add(Relation."Relation No.");
            until Relation.Next() = 0;

        foreach RelationNo in RelationNos do begin
            Clear(Holds);
            if not TryConditionsHold(SourceRef, FieldNo, RelationNo, Holds) then
                continue;
            if not Holds then
                continue;
            Relation.SetRange("Relation No.", RelationNo);
            Relation.FindFirst();
            RelatedTableID := Relation."Related Table ID";
            RelatedFieldNo := Relation."Related Field No.";
            exit(RelatedTableID <> 0);
        end;
    end;

    procedure FindRelatedRecord(SourceRef: RecordRef; FieldNo: Integer; var TargetRef: RecordRef): Boolean
    var
        RelatedTableID: Integer;
        RelatedFieldNo: Integer;
        Found: Boolean;
    begin
        if IsBlank(SourceRef.Field(FieldNo)) then
            exit(false);
        if not GetActiveRelation(SourceRef, FieldNo, RelatedTableID, RelatedFieldNo) then
            exit(false);
        if RelatedTableID >= 2000000000 then
            exit(false);
        if SkippedTables.Contains(RelatedTableID) then
            exit(false);
        LogMgt.Log(RelatedTableID, 'reference open');
        TargetRef.Close();
        TargetRef.Open(RelatedTableID);
        FindRelated(SourceRef, FieldNo, RelatedFieldNo, TargetRef, Found);
        exit(Found);
    end;

    procedure ApplySamePrimaryKeyFilters(SourceRef: RecordRef; var TargetRef: RecordRef; SkipTargetFieldNo: Integer)
    var
        SourceFieldRef: FieldRef;
        TargetFieldRef: FieldRef;
        SourceKeyRef: KeyRef;
        TargetKeyRef: KeyRef;
        SourceFieldNos: Dictionary of [Text, Integer];
        Index: Integer;
    begin
        SourceKeyRef := SourceRef.KeyIndex(1);
        for Index := 1 to SourceKeyRef.FieldCount() do begin
            SourceFieldRef := SourceKeyRef.FieldIndex(Index);
            SourceFieldNos.Add(SourceFieldRef.Name(), SourceFieldRef.Number());
        end;

        TargetKeyRef := TargetRef.KeyIndex(1);
        for Index := 1 to TargetKeyRef.FieldCount() do begin
            TargetFieldRef := TargetKeyRef.FieldIndex(Index);
            if TargetFieldRef.Number() = SkipTargetFieldNo then
                continue;
            if not SourceFieldNos.ContainsKey(TargetFieldRef.Name()) then
                continue;
            SourceFieldRef := SourceRef.Field(SourceFieldNos.Get(TargetFieldRef.Name()));
            if SourceFieldRef.Type() = TargetFieldRef.Type() then
                TargetFieldRef.SetRange(SourceFieldRef.Value());
        end;
    end;

    // A lookup without a filter on the first field of a key reads the whole table.
    procedure SelectFilteredKey(var TargetRef: RecordRef): Boolean
    var
        TargetKeyRef: KeyRef;
        Index: Integer;
    begin
        for Index := 1 to TargetRef.KeyCount() do begin
            TargetKeyRef := TargetRef.KeyIndex(Index);
            if TargetKeyRef.Active() then
                if TargetRef.Field(TargetKeyRef.FieldIndex(1).Number()).GetFilter() <> '' then begin
                    if Index > 1 then
                        TargetRef.CurrentKeyIndex(Index);
                    exit(true);
                end;
        end;
    end;

    procedure GetPrimaryKeyFields(TableID: Integer; var FieldNos: List of [Integer])
    var
        RecRef: RecordRef;
        KeyRef: KeyRef;
        Index: Integer;
    begin
        if not PrimaryKeyFields.ContainsKey(TableID) then begin
            Clear(FieldNos);
            LogMgt.Log(TableID, 'key open');
            RecRef.Open(TableID);
            KeyRef := RecRef.KeyIndex(1);
            for Index := 1 to KeyRef.FieldCount() do
                FieldNos.Add(KeyRef.FieldIndex(Index).Number());
            PrimaryKeyFields.Add(TableID, FieldNos);
        end;
        FieldNos := PrimaryKeyFields.Get(TableID);
    end;

    procedure IsPrimaryKeyField(TableID: Integer; FieldNo: Integer): Boolean
    var
        FieldNos: List of [Integer];
    begin
        GetPrimaryKeyFields(TableID, FieldNos);
        exit(FieldNos.Contains(FieldNo));
    end;

    procedure IsBlank(FieldRef: FieldRef): Boolean
    var
        EmptyGuid: Guid;
    begin
        case FieldRef.Type() of
            FieldType::Guid:
                begin
                    EmptyGuid := FieldRef.Value();
                    exit(IsNullGuid(EmptyGuid));
                end;
            FieldType::Integer, FieldType::BigInteger, FieldType::Decimal:
                exit(Format(FieldRef.Value()) = '0');
            else
                exit(Format(FieldRef.Value()) = '');
        end;
    end;

    local procedure LoadTable(TableID: Integer)
    var
        Relation: Record "Table Relations Metadata";
        Field: Record Field;
    begin
        if LoadedTables.ContainsKey(TableID) then
            exit;
        LoadedTables.Add(TableID, true);
        LogMgt.Log(TableID, 'load relations');
        Relation.SetRange("Table ID", TableID);
        if Relation.FindSet() then
            repeat
                if Field.Get(TableID, Relation."Field No.") then
                    if IsUsableField(Field) then begin
                        TempRelation := Relation;
                        TempRelation.Insert();
                    end;
            until Relation.Next() = 0;
    end;

    local procedure LoadChildren(ParentTableID: Integer)
    var
        Relation: Record "Table Relations Metadata";
        TableMetadata: Record "Table Metadata";
        ChildTableIDs: List of [Integer];
        ChildTableID: Integer;
    begin
        if LoadedChildren.ContainsKey(ParentTableID) then
            exit;
        LoadedChildren.Add(ParentTableID, true);
        LogMgt.Log(ParentTableID, 'load children');
        Relation.SetRange("Related Table ID", ParentTableID);
        Relation.SetRange("Condition No.", 1);
        if Relation.FindSet() then
            repeat
                if not ChildTableIDs.Contains(Relation."Table ID") then
                    ChildTableIDs.Add(Relation."Table ID");
            until Relation.Next() = 0;

        foreach ChildTableID in ChildTableIDs do
            if TableMetadata.Get(ChildTableID) then
                if (TableMetadata.TableType = TableMetadata.TableType::Normal) and TableMetadata.DataPerCompany and
                   (TableMetadata.ObsoleteState <> TableMetadata.ObsoleteState::Removed) and (ChildTableID < 2000000000)
                then
                    LoadTable(ChildTableID);
    end;

    local procedure IsUsableField(Field: Record Field): Boolean
    begin
        exit((Field."No." < 2000000000) and (Field.Class = Field.Class::Normal) and Field.Enabled and
            (Field.ObsoleteState <> Field.ObsoleteState::Removed));
    end;

    // Read only: inserting a temporary record would run the insert subscribers of other apps.
    [TryFunction]
    local procedure TryConditionsHold(SourceRef: RecordRef; FieldNo: Integer; RelationNo: Integer; var Holds: Boolean)
    var
        Condition: Record "Table Relations Metadata" temporary;
        CheckRef: RecordRef;
    begin
        Holds := true;
        Condition.Copy(TempRelation, true);
        Condition.Reset();
        Condition.SetRange("Table ID", SourceRef.Number());
        Condition.SetRange("Field No.", FieldNo);
        Condition.SetRange("Relation No.", RelationNo);
        Condition.SetFilter("Condition Field No.", '<>0');
        if Condition.IsEmpty() then
            exit;

        CheckRef.Open(SourceRef.Number());
        CheckRef.FilterGroup(2);
        CheckRef.Field(CheckRef.SystemIdNo()).SetRange(SourceRef.Field(SourceRef.SystemIdNo()).Value());
        CheckRef.FilterGroup(0);
        Condition.FindSet();
        repeat
            CheckRef.Field(Condition."Condition Field No.").SetFilter(Condition."Condition Value");
        until Condition.Next() = 0;
        Holds := not CheckRef.IsEmpty();
    end;

    // No TryFunction: reading some tables writes, which a TryFunction does not allow.
    local procedure FindRelated(SourceRef: RecordRef; FieldNo: Integer; RelatedFieldNo: Integer; var TargetRef: RecordRef; var Found: Boolean)
    begin
        TargetRef.Field(RelatedFieldNo).SetRange(SourceRef.Field(FieldNo).Value());
        ApplySamePrimaryKeyFilters(SourceRef, TargetRef, RelatedFieldNo);
        Found := TargetRef.FindFirst();
    end;
}
