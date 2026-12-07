namespace ReproKit.Test;

using ReproKit;
using System.Environment;
using System.IO;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 98616 "Repro Importer Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure ExportedKitImportsIntoNewCompany()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        TestItem: Record "Repro Test Item";
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ImportedKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        Exporter: Codeunit "Repro Kit Exporter";
        Importer: Codeunit "Repro Kit Importer";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        TempBlob: Codeunit "Temp Blob";
        TargetRef: RecordRef;
        InStr: InStream;
        ExpectedPeriod: Text;
    begin
        Cleanup();
        TestHeader := Library.CreateHeader('H1');
        TestItem := Library.CreateItem('I1', '');
        TestLine := Library.CreateLine('H1', 10000, TestLine.Type::Item, 'I1');
        Evaluate(TestLine.Period, '<1M>');
        Evaluate(TestLine.Length, '1500');
        TestLine.Quantity := 12.5;
        TestLine."Reference Id" := CreateGuid();
        TestLine.Mode := TestLine.Mode::Second;
        TestLine.Description := 'Ärger "Ü" & Co';
        TestLine.Modify(false);
        ExpectedPeriod := Format(TestLine.Period);
        ReproKit := Library.CreateKit('TEST-IMP', TestHeader, 0);
        Exporter.BuildKit(ReproKit, TempBlob);

        TempBlob.CreateInStream(InStr);
        Importer.Open(InStr);
        Importer.Import(ImportedKit);
        Importer.Close();

        Assert.AreEqual('TEST-IMP', ImportedKit.Code, 'Wrong kit code.');
        Assert.AreEqual(ImportedKit.Origin::Imported, ImportedKit.Origin, 'Wrong origin.');
        Assert.AreEqual(ImportedKit.Status::"Company Created", ImportedKit.Status, 'Wrong status.');
        Assert.AreEqual('REPRO-TEST-IMP', ImportedKit."Company Name", 'Wrong company name.');
        Assert.IsTrue(Company.Get('REPRO-TEST-IMP'), 'The company was not created.');
        TargetRef.Open(Database::"Repro Test Line", false, 'REPRO-TEST-IMP');
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of lines in the new company.');
        Assert.IsTrue(TargetRef.GetBySystemId(TestLine.SystemId), 'The line has another system id in the new company.');
        Assert.AreEqual(ExpectedPeriod, Format(TargetRef.Field(TestLine.FieldNo(Period)).Value()), 'The date formula differs.');
        Assert.AreEqual(Format(TestLine.Length), Format(TargetRef.Field(TestLine.FieldNo(Length)).Value()), 'The duration differs.');
        Assert.AreEqual(Format(TestLine.Quantity), Format(TargetRef.Field(TestLine.FieldNo(Quantity)).Value()), 'The quantity differs.');
        Assert.AreEqual(Format(TestLine."Reference Id"), Format(TargetRef.Field(TestLine.FieldNo("Reference Id")).Value()), 'The guid differs.');
        Assert.AreEqual(Format(TestLine.Mode), Format(TargetRef.Field(TestLine.FieldNo(Mode)).Value()), 'The option differs.');
        Assert.AreEqual(TestLine.Description, Format(TargetRef.Field(TestLine.FieldNo(Description)).Value()), 'The text differs.');
        TargetRef.Close();
        TargetRef.Open(Database::"Repro Test Item", false, 'REPRO-TEST-IMP');
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of items in the new company.');
        TargetRef.Close();
        ReproKitTable.Get('TEST-IMP', Database::"Repro Test Line");
        Assert.AreEqual(1, ReproKitTable."No. of Copied Records", 'Wrong number of copied lines.');
        Assert.AreEqual(0, ReproKitTable."No. of Failed Records", 'Wrong number of failed lines.');

        ReproKitMgt.DeleteCompany(ImportedKit);

        Assert.IsFalse(Company.Get('REPRO-TEST-IMP'), 'The company still exists.');
        Cleanup();
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure UnknownTableAndFieldAreSkipped()
    var
        ImportedKit: Record "Repro Kit";
        HeaderKit: Record "Repro Kit Table";
        GoneKit: Record "Repro Kit Table";
        Company: Record Company;
        Importer: Codeunit "Repro Kit Importer";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        TargetRef: RecordRef;
        OutStr: OutStream;
        InStr: InStream;
        HeaderSystemId: Guid;
    begin
        Cleanup();
        HeaderSystemId := CreateGuid();
        DataCompression.CreateZipArchive();
        AddEntry(DataCompression, 'manifest.json', GetSkipManifest());
        AddEntry(DataCompression, StrSubstNo('tables/%1.json', Database::"Repro Test Header"), StrSubstNo('[{"1":"HX","2":"Described","99":"zzz","2000000000":"%1"}]', Format(HeaderSystemId, 0, 9)));
        AddEntry(DataCompression, 'tables/98699.json', '[{"1":"A"},{"1":"B"}]');
        TempBlob.CreateOutStream(OutStr);
        DataCompression.SaveZipArchive(OutStr);
        DataCompression.CloseZipArchive();

        TempBlob.CreateInStream(InStr);
        Importer.Open(InStr);
        Importer.Import(ImportedKit);
        Importer.Close();

        TargetRef.Open(Database::"Repro Test Header", false, ImportedKit."Company Name");
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of headers.');
        Assert.IsTrue(TargetRef.GetBySystemId(HeaderSystemId), 'The header has another system id.');
        TargetRef.Close();
        HeaderKit.Get('TEST-SKIP', Database::"Repro Test Header");
        Assert.AreEqual(1, HeaderKit."No. of Copied Records", 'The header was not copied.');
        Assert.AreNotEqual('', HeaderKit."Skip Reason", 'The skipped field is not noted.');
        GoneKit.Get('TEST-SKIP', 98699);
        Assert.AreEqual(GoneKit.Reason::Skipped, GoneKit.Reason, 'The missing table is not skipped.');
        Assert.AreEqual(0, GoneKit."No. of Copied Records", 'Records of a missing table were copied.');

        ReproKitMgt.DeleteCompany(ImportedKit);

        Assert.IsFalse(Company.Get('REPRO-TEST-SKIP'), 'The company still exists.');
        Cleanup();
    end;

    [Test]
    procedure OtherMajorVersionOnlyWarns()
    var
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Manifest: JsonObject;
    begin
        Cleanup();
        Manifest.ReadFrom('{"formatVersion":"1","kitCode":"TEST-VER","anonymized":true,"apps":[{"id":"437dbf0e-84ff-417a-965d-ed2bb9650972","name":"Base Application","publisher":"Microsoft","version":"1.0.0.0"}]}');

        Compatibility.Check(Manifest, CheckLines);

        Assert.IsFalse(Compatibility.HasBlockingLines(CheckLines), 'A different major version blocked the import.');
        CheckLines.SetRange(Severity, CheckLines.Severity::Warning);
        Assert.AreEqual(1, CheckLines.Count(), 'The different major version is not reported.');
    end;

    [Test]
    procedure MissingAppAndOtherAppVersionOnlyWarn()
    var
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Manifest: JsonObject;
    begin
        Cleanup();
        Manifest.ReadFrom('{"formatVersion":"1","kitCode":"TEST-APPS","anonymized":true,"apps":['
            + '{"id":"11111111-2222-3333-4444-555555555555","name":"Missing App","publisher":"Somebody","version":"1.0.0.0"},'
            + '{"id":"3b7d2f4e-9a61-4c58-8e2d-5f1a7c0b9d34","name":"Repro Kit","publisher":"Waldemar Brakowski","version":"0.0.0.1"}]}');

        Compatibility.Check(Manifest, CheckLines);

        Assert.IsFalse(Compatibility.HasBlockingLines(CheckLines), 'A missing app or another app version blocked the import.');
        CheckLines.SetRange(Severity, CheckLines.Severity::Warning);
        Assert.AreEqual(2, CheckLines.Count(), 'The missing app and the other app version are not both reported.');
    end;

    [Test]
    procedure OtherFieldTypeOnlyWarns()
    var
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Manifest: JsonObject;
    begin
        Cleanup();
        Manifest.ReadFrom(StrSubstNo('{"formatVersion":"1","kitCode":"TEST-TYPE","anonymized":true,"tables":[{"id":%1,"name":"Header","records":1,"fields":[{"no":1,"type":"Decimal"}]}]}', Database::"Repro Test Header"));

        Compatibility.Check(Manifest, CheckLines);

        Assert.IsFalse(Compatibility.HasBlockingLines(CheckLines), 'A field with another type blocked the import.');
        CheckLines.SetRange(Severity, CheckLines.Severity::Warning);
        Assert.AreEqual(1, CheckLines.Count(), 'The field with another type is not reported.');
    end;

    [Test]
    procedure KitWithCompanyBlocks()
    var
        ReproKit: Record "Repro Kit";
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Manifest: JsonObject;
    begin
        Cleanup();
        ReproKit.Init();
        ReproKit.Code := 'TEST-HAS';
        ReproKit.Insert(false);
        ReproKit."Company Name" := 'REPRO-TEST-HAS';
        ReproKit."Company Id" := CreateGuid();
        ReproKit.Modify(false);
        Manifest.ReadFrom('{"formatVersion":"1","kitCode":"TEST-HAS"}');

        Compatibility.Check(Manifest, CheckLines);

        Assert.IsTrue(Compatibility.HasBlockingLines(CheckLines), 'A kit that has a company did not block.');
        Cleanup();
    end;

    [Test]
    procedure ImportedKitCannotBeCollectedOrCreatedLocally()
    var
        ReproKit: Record "Repro Kit";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
    begin
        Cleanup();
        ReproKit.Init();
        ReproKit.Code := 'TEST-IMPK';
        ReproKit.Origin := ReproKit.Origin::Imported;
        ReproKit.Insert(false);

        asserterror ReproKitMgt.CreateCompany(ReproKit);
        Assert.ExpectedError('was imported from a file');

        asserterror ReproKitMgt.Collect(ReproKit);
        Assert.ExpectedError('was imported from a file');

        asserterror ReproKitMgt.ExportToFile(ReproKit);
        Assert.ExpectedError('was imported from a file');
        Cleanup();
    end;

    [Test]
    procedure NoBlockingLinesForMatchingFile()
    var
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Manifest: JsonObject;
    begin
        Cleanup();
        Manifest.ReadFrom('{"formatVersion":"1","kitCode":"TEST-OK","tables":[]}');

        Compatibility.Check(Manifest, CheckLines);

        Assert.IsFalse(Compatibility.HasBlockingLines(CheckLines), 'A matching file was blocked.');
    end;

    [Test]
    procedure FileThatIsNotAZipIsRejected()
    var
        Importer: Codeunit "Repro Kit Importer";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr);
        OutStr.WriteText('This is no zip file.');
        TempBlob.CreateInStream(InStr);

        asserterror Importer.Open(InStr);

        Assert.ExpectedError('The file is not a kit file.');
    end;

    [Test]
    procedure ZipWithoutManifestIsRejected()
    var
        Importer: Codeunit "Repro Kit Importer";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        DataCompression.CreateZipArchive();
        AddEntry(DataCompression, 'other.json', '{}');
        TempBlob.CreateOutStream(OutStr);
        DataCompression.SaveZipArchive(OutStr);
        DataCompression.CloseZipArchive();
        TempBlob.CreateInStream(InStr);

        asserterror Importer.Open(InStr);

        Assert.ExpectedError('The kit file has no manifest.');
    end;

    [Test]
    procedure UnknownFormatVersionIsRejected()
    var
        Importer: Codeunit "Repro Kit Importer";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        DataCompression.CreateZipArchive();
        AddEntry(DataCompression, 'manifest.json', '{"formatVersion":"99","kitCode":"TEST-FMT"}');
        TempBlob.CreateOutStream(OutStr);
        DataCompression.SaveZipArchive(OutStr);
        DataCompression.CloseZipArchive();
        TempBlob.CreateInStream(InStr);

        asserterror Importer.Open(InStr);

        Assert.ExpectedError('The kit file has the format version 99. This app reads version 1.');
    end;

    local procedure GetSkipManifest(): Text
    begin
        exit(
            '{"formatVersion":"1","kitCode":"TEST-SKIP","description":"Skip test","sourceCompany":"Elsewhere","applicationVersion":"XX Business Central 1.0","rootTableId":98600,"rootFilter":"",' +
            '"apps":[],"tables":[' +
            '{"id":98600,"name":"Repro Test Header","records":1,"reason":"Root","truncated":false,"file":"tables/98600.json","fields":[' +
            '{"no":1,"name":"Code","type":"Code"},{"no":2,"name":"Description","type":"Text"},{"no":99,"name":"Gone","type":"Text"}]},' +
            '{"id":98699,"name":"Gone Table","records":2,"reason":"Detail","truncated":false,"file":"tables/98699.json","fields":[{"no":1,"name":"Code","type":"Code"}]}' +
            ']}');
    end;

    local procedure AddEntry(var DataCompression: Codeunit "Data Compression"; EntryName: Text; Content: Text)
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(Content);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        DataCompression.AddEntry(InStr, EntryName);
    end;

    local procedure Cleanup()
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
    begin
        Company.SetFilter(Name, 'REPRO-TEST*');
        Company.DeleteAll(false);
        ReproKit.SetFilter("Code", 'TEST*');
        ReproKit.DeleteAll(false);
        ReproKitTable.SetFilter("Kit Code", 'TEST*');
        ReproKitTable.DeleteAll(false);
        Library.ClearData();
        Commit();
    end;
}
