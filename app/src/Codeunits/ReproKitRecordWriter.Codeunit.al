namespace ReproKit;

codeunit 98516 "Repro Kit Record Writer"
{
    var
        KitRecords: Record "Repro Kit Record" temporary;
        FieldNos: List of [Integer];
        TargetCompanyName: Text[30];
        TableID: Integer;
        Copied: Integer;

    trigger OnRun()
    begin
        CopyRecords();
    end;

    procedure SetData(NewTableID: Integer; NewTargetCompanyName: Text[30]; NewFieldNos: List of [Integer]; var NewKitRecords: Record "Repro Kit Record" temporary)
    begin
        TableID := NewTableID;
        TargetCompanyName := NewTargetCompanyName;
        FieldNos := NewFieldNos;
        KitRecords.Copy(NewKitRecords, true);
    end;

    procedure GetCopied(): Integer
    begin
        exit(Copied);
    end;

    local procedure CopyRecords()
    var
        SourceRef: RecordRef;
        TargetRef: RecordRef;
    begin
        Copied := 0;
        SourceRef.Open(TableID);
        TargetRef.Open(TableID, false, TargetCompanyName);
        if KitRecords.FindSet() then
            repeat
                if SourceRef.GetBySystemId(KitRecords."Record System Id") then
                    if InsertCopy(SourceRef, TargetRef) then
                        Copied += 1;
            until KitRecords.Next() = 0;
    end;

    local procedure InsertCopy(SourceRef: RecordRef; var TargetRef: RecordRef): Boolean
    var
        SourceFieldRef: FieldRef;
        TargetFieldRef: FieldRef;
        FieldNo: Integer;
    begin
        TargetRef.Init();
        foreach FieldNo in FieldNos do begin
            SourceFieldRef := SourceRef.Field(FieldNo);
            TargetFieldRef := TargetRef.Field(FieldNo);
            TargetFieldRef.Value := SourceFieldRef.Value();
        end;
        SourceFieldRef := SourceRef.Field(SourceRef.SystemIdNo());
        TargetFieldRef := TargetRef.Field(TargetRef.SystemIdNo());
        TargetFieldRef.Value := SourceFieldRef.Value();
        exit(TargetRef.Insert(false, true));
    end;
}
