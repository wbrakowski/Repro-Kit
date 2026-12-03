namespace ReproKit;

using System.Reflection;

codeunit 98508 "Repro Kit Copier"
{
    var
        CopyingTxt: Label 'Copying the records into the new company...\Tables copied: #1#####\Tables in the kit: #3#####\Current table: #2##############################', Locked = true;
    procedure CopyKit(var ReproKit: Record "Repro Kit"; var TempReproKitRecord: Record "Repro Kit Record" temporary)
    var
        KitRecords: Record "Repro Kit Record" temporary;
        Window: Dialog;
        TableID: Integer;
        TablesTotal: Integer;
        TablesDone: Integer;
    begin
        TablesTotal := CountTables(TempReproKitRecord);
        if GuiAllowed() then
            Window.Open(CopyingTxt);
        repeat
            TempReproKitRecord.Reset();
            TempReproKitRecord.SetFilter("Table ID", '>%1', TableID);
            if not TempReproKitRecord.FindFirst() then begin
                if GuiAllowed() then
                    Window.Close();
                exit;
            end;
            TableID := TempReproKitRecord."Table ID";
            TablesDone += 1;
            if GuiAllowed() then begin
                Window.Update(1, TablesDone - 1);
                Window.Update(2, GetTableCaption(ReproKit.Code, TableID));
                Window.Update(3, TablesTotal);
            end;
            KitRecords.Copy(TempReproKitRecord, true);
            KitRecords.SetRange("Table ID", TableID);
            CopyTable(ReproKit, TableID, KitRecords);
            Commit();
        until false;
    end;

    local procedure CountTables(var TempReproKitRecord: Record "Repro Kit Record" temporary) TablesTotal: Integer
    var
        TableIDs: List of [Integer];
    begin
        TempReproKitRecord.Reset();
        if TempReproKitRecord.FindSet() then
            repeat
                if not TableIDs.Contains(TempReproKitRecord."Table ID") then
                    TableIDs.Add(TempReproKitRecord."Table ID");
            until TempReproKitRecord.Next() = 0;
        TablesTotal := TableIDs.Count();
        if TablesTotal = 0 then
            TablesTotal := 1;
    end;

    local procedure GetTableCaption(KitCode: Code[20]; TableID: Integer): Text
    var
        ReproKitTable: Record "Repro Kit Table";
    begin
        if ReproKitTable.Get(KitCode, TableID) then
            exit(ReproKitTable."Table Caption");
        exit(Format(TableID));
    end;

    local procedure CopyTable(ReproKit: Record "Repro Kit"; TableID: Integer; var KitRecords: Record "Repro Kit Record" temporary)
    var
        ReproKitTable: Record "Repro Kit Table";
        Writer: Codeunit "Repro Kit Record Writer";
        FieldNos: List of [Integer];
        Copied: Integer;
    begin
        GetCopyFields(TableID, FieldNos);
        Commit();
        Writer.SetData(TableID, ReproKit."Company Name", FieldNos, KitRecords);
        if Writer.Run() then
            Copied := Writer.GetCopied()
        else
            Copied := CopyOneByOne(TableID, ReproKit."Company Name", FieldNos, KitRecords);

        if not ReproKitTable.Get(ReproKit.Code, TableID) then
            exit;
        ReproKitTable."No. of Copied Records" := Copied;
        ReproKitTable."No. of Failed Records" := KitRecords.Count() - Copied;
        ReproKitTable.Modify(false);
    end;

    // Slow path for a table where one record made the whole table fail, for example through a subscriber that raises an error.
    local procedure CopyOneByOne(TableID: Integer; TargetCompanyName: Text[30]; FieldNos: List of [Integer]; var KitRecords: Record "Repro Kit Record" temporary) Copied: Integer
    var
        SingleRecord: Record "Repro Kit Record" temporary;
        Writer: Codeunit "Repro Kit Record Writer";
    begin
        SingleRecord.Copy(KitRecords, true);
        KitRecords.FindSet();
        repeat
            SingleRecord.SetRange("Record System Id", KitRecords."Record System Id");
            Commit();
            Clear(Writer);
            Writer.SetData(TableID, TargetCompanyName, FieldNos, SingleRecord);
            if Writer.Run() then
                Copied += Writer.GetCopied();
        until KitRecords.Next() = 0;
    end;

    local procedure GetCopyFields(TableID: Integer; var FieldNos: List of [Integer])
    var
        Field: Record Field;
    begin
        Clear(FieldNos);
        Field.SetRange(TableNo, TableID);
        Field.SetFilter("No.", '<%1', 2000000000);
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetRange(Enabled, true);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        Field.SetFilter(Type, '<>%1&<>%2&<>%3', Field.Type::BLOB, Field.Type::Media, Field.Type::MediaSet);
        if Field.FindSet() then
            repeat
                FieldNos.Add(Field."No.");
            until Field.Next() = 0;
    end;
}
