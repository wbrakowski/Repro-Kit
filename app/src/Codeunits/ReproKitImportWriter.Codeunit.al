namespace ReproKit;

codeunit 98526 "Repro Kit Import Writer"
{
    var
        Converter: Codeunit "Repro Kit Value Converter";
        RecordsJson: JsonArray;
        FieldNos: List of [Integer];
        TargetCompanyName: Text[30];
        TableID: Integer;
        Inserted: Integer;

    trigger OnRun()
    begin
        InsertRecords();
    end;

    procedure SetData(NewTableID: Integer; NewTargetCompanyName: Text[30]; NewRecords: JsonArray; NewFieldNos: List of [Integer])
    begin
        TableID := NewTableID;
        TargetCompanyName := NewTargetCompanyName;
        RecordsJson := NewRecords;
        FieldNos := NewFieldNos;
    end;

    procedure GetInserted(): Integer
    begin
        exit(Inserted);
    end;

    local procedure InsertRecords()
    var
        TargetRef: RecordRef;
        RecordToken: JsonToken;
    begin
        Inserted := 0;
        TargetRef.Open(TableID, false, TargetCompanyName);
        foreach RecordToken in RecordsJson do
            if InsertRecord(RecordToken.AsObject(), TargetRef) then
                Inserted += 1;
    end;

    local procedure InsertRecord(RecordJson: JsonObject; var TargetRef: RecordRef): Boolean
    var
        TargetField: FieldRef;
        ValueToken: JsonToken;
        FieldNo: Integer;
    begin
        TargetRef.Init();
        foreach FieldNo in FieldNos do begin
            if not RecordJson.Get(Format(FieldNo), ValueToken) then
                continue;
            TargetField := TargetRef.Field(FieldNo);
            Converter.FromText(TargetField, ValueToken.AsValue().AsText());
        end;
        if RecordJson.Get(Format(TargetRef.SystemIdNo()), ValueToken) then begin
            TargetField := TargetRef.Field(TargetRef.SystemIdNo());
            Converter.FromText(TargetField, ValueToken.AsValue().AsText());
        end;
        exit(TargetRef.Insert(false, true));
    end;
}
