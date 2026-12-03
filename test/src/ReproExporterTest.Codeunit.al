namespace ReproKit.Test;

using ReproKit;
using System.IO;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 98615 "Repro Exporter Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";
        Exporter: Codeunit "Repro Kit Exporter";

    [Test]
    procedure ManifestAndTableFilesMatchTheKit()
    var
        TestHeader: Record "Repro Test Header";
        TestItem: Record "Repro Test Item";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        Manifest: JsonObject;
        TableJson: JsonObject;
        RecordsJson: JsonArray;
        Token: JsonToken;
        Entries: List of [Text];
        InStr: InStream;
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        TestHeader.Description := 'Ärger "Ü" & Co';
        TestHeader.Modify(false);
        TestItem := Library.CreateItem('I1', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Item, 'I1');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);

        Exporter.BuildKit(ReproKit, TempBlob);

        TempBlob.CreateInStream(InStr);
        DataCompression.OpenZipArchive(InStr, false);
        DataCompression.GetEntryList(Entries);
        Assert.IsTrue(Entries.Contains('manifest.json'), 'The manifest is missing.');
        Assert.IsTrue(Entries.Contains(StrSubstNo('tables/%1.json', Database::"Repro Test Header")), 'The header file is missing.');

        Manifest.ReadFrom(ReadEntry(DataCompression, 'manifest.json'));
        Assert.AreEqual('1', GetText(Manifest, 'formatVersion'), 'Format version.');
        Assert.AreEqual('T1', GetText(Manifest, 'kitCode'), 'Kit code.');
        Assert.AreEqual(Database::"Repro Test Header", GetInteger(Manifest, 'rootTableId'), 'Root table.');
        Manifest.Get('apps', Token);
        Assert.IsTrue(Token.AsArray().Count() > 0, 'No apps in the manifest.');

        TableJson := FindTable(Manifest, Database::"Repro Test Header");
        Assert.AreEqual(1, GetInteger(TableJson, 'records'), 'Records of the header table.');
        Assert.AreEqual(StrSubstNo('tables/%1.json', Database::"Repro Test Header"), GetText(TableJson, 'file'), 'File name.');
        TableJson := FindTable(Manifest, Database::"Repro Test Line");
        Assert.AreEqual(1, GetInteger(TableJson, 'records'), 'Records of the line table.');

        RecordsJson.ReadFrom(ReadEntry(DataCompression, StrSubstNo('tables/%1.json', Database::"Repro Test Header")));
        Assert.AreEqual(1, RecordsJson.Count(), 'Records in the header file.');
        RecordsJson.Get(0, Token);
        Assert.AreEqual('H1', GetText(Token.AsObject(), '1'), 'Code of the header.');
        Assert.AreEqual('Ärger "Ü" & Co', GetText(Token.AsObject(), '2'), 'Description of the header.');
        Assert.IsTrue(Token.AsObject().Contains('2000000000'), 'SystemId is missing.');
        DataCompression.CloseZipArchive();
    end;

    local procedure FindTable(Manifest: JsonObject; TableID: Integer): JsonObject
    var
        Token: JsonToken;
        TableToken: JsonToken;
    begin
        Manifest.Get('tables', Token);
        foreach TableToken in Token.AsArray() do
            if GetInteger(TableToken.AsObject(), 'id') = TableID then
                exit(TableToken.AsObject());
        Assert.Fail(StrSubstNo('Table %1 is not in the manifest.', TableID));
    end;

    local procedure GetText(Obj: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        Obj.Get(PropertyName, Token);
        exit(Token.AsValue().AsText());
    end;

    local procedure GetInteger(Obj: JsonObject; PropertyName: Text): Integer
    var
        Token: JsonToken;
    begin
        Obj.Get(PropertyName, Token);
        exit(Token.AsValue().AsInteger());
    end;

    local procedure ReadEntry(var DataCompression: Codeunit "Data Compression"; EntryName: Text): Text
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
        Content: Text;
        Length: Integer;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        Length := DataCompression.ExtractEntry(EntryName, OutStr);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.ReadText(Content);
        exit(Content);
    end;
}
