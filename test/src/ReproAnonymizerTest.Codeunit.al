namespace ReproKit.Test;

using ReproKit;
using System.Environment;
using System.IO;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 98621 "Repro Anonymizer Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";
        Classifier: Codeunit "Repro Kit Field Classifier";
        PersonNameTok: Label 'Ada Example', Locked = true;
        AddressTok: Label 'Example Road 12', Locked = true;
        EMailTok: Label 'ada@example.test', Locked = true;
        PhoneTok: Label '+49 30 1234-56', Locked = true;
        IbanTok: Label 'DE02120300000000202051', Locked = true;

    [Test]
    procedure ClassifierFindsThePersonalFields()
    var
        TestPerson: Record "Repro Test Person";
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        Library.ClearData();

        Classifier.GetFields(Database::"Repro Test Person", TempPersonalField);

        AssertCategory(TempPersonalField, TestPerson.FieldNo(Name), TempPersonalField.Category::Name);
        AssertCategory(TempPersonalField, TestPerson.FieldNo("Search Name"), TempPersonalField.Category::Name);
        AssertCategory(TempPersonalField, TestPerson.FieldNo("VAT Representative"), TempPersonalField.Category::Name);
        AssertCategory(TempPersonalField, TestPerson.FieldNo(Address), TempPersonalField.Category::Address);
        AssertCategory(TempPersonalField, TestPerson.FieldNo("E-Mail"), TempPersonalField.Category::"E-Mail");
        AssertCategory(TempPersonalField, TestPerson.FieldNo("ABC E-MailXYZ"), TempPersonalField.Category::"E-Mail");
        AssertCategory(TempPersonalField, TestPerson.FieldNo("Phone No."), TempPersonalField.Category::Phone);
        AssertCategory(TempPersonalField, TestPerson.FieldNo(IBAN), TempPersonalField.Category::Bank);
        Assert.IsFalse(TempPersonalField.Get(Database::"Repro Test Person", TestPerson.FieldNo("No.")), 'A primary key field can be replaced.');
        Assert.IsFalse(TempPersonalField.Get(Database::"Repro Test Person", TestPerson.FieldNo("Header Code")), 'A field with a table relation can be replaced.');
        Assert.IsFalse(TempPersonalField.Get(Database::"Repro Test Person", TestPerson.FieldNo(Notes)), 'A BLOB field can be replaced.');
    end;

    [Test]
    procedure RelationToANameIsNoReference()
    var
        TestPersonDoc: Record "Repro Test Person Doc";
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        Library.ClearData();

        Classifier.GetFields(Database::"Repro Test Person Doc", TempPersonalField);

        AssertCategory(TempPersonalField, TestPersonDoc.FieldNo("Person Name"), TempPersonalField.Category::Name);
        Assert.IsFalse(TempPersonalField.Get(Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("Person No.")), 'A reference to a key can be replaced.');
        TempPersonalField.Get(Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("Layout Name"));
        Assert.AreEqual(TempPersonalField.Action::" ", TempPersonalField.Action, 'A technical name is replaced.');
    end;

    [Test]
    procedure NameNeedsAPersonFieldOrAPartyWord()
    var
        TestNamed: Record "Repro Test Named";
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        Library.ClearData();

        Classifier.GetFields(Database::"Repro Test Named", TempPersonalField);

        TempPersonalField.Get(Database::"Repro Test Named", TestNamed.FieldNo(Name));
        Assert.AreEqual(TempPersonalField.Action::" ", TempPersonalField.Action, 'A name in a table without person fields is replaced.');
        AssertCategory(TempPersonalField, TestNamed.FieldNo("Customer Name"), TempPersonalField.Category::Name);
        TempPersonalField.Get(Database::"Repro Test Named", TestNamed.FieldNo("Contact No."));
        Assert.AreEqual(TempPersonalField.Action::" ", TempPersonalField.Action, 'A number that points to a contact is replaced.');
    end;

    [Test]
    procedure SameValueGetsTheSameReplacement()
    var
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        Category: Enum "Repro Kit Field Category";
        Replaced: Text;
    begin
        Anonymizer.StartRun();

        Replaced := Anonymizer.Replace(PersonNameTok, Category::Name, 100);

        Assert.AreNotEqual(PersonNameTok, Replaced, 'The name was not replaced.');
        Assert.AreEqual(Replaced, Anonymizer.Replace(PersonNameTok, Category::Name, 50), 'The same value got two replacements.');
        Assert.AreEqual(Replaced, Anonymizer.Replace(UpperCase(PersonNameTok), Category::Address, 50), 'Upper case changed the replacement.');
        Assert.AreNotEqual(Replaced, Anonymizer.Replace('Bob Example', Category::Name, 100), 'Two values got the same replacement.');
        Assert.AreEqual(StrLen(PersonNameTok), StrLen(Replaced), 'The length changed.');
        Assert.IsTrue(Replaced.StartsWith('ANON-'), 'The replacement is not marked.');
        Assert.AreEqual('', Anonymizer.Replace('', Category::Name, 100), 'An empty value was filled.');
        Assert.AreEqual(3, StrLen(Anonymizer.Replace('Abc', Category::Name, 100)), 'The length of a short value changed.');
    end;

    [Test]
    procedure EMailAndNumbersKeepTheirShape()
    var
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        Category: Enum "Repro Kit Field Category";
        Replaced: Text;
    begin
        Anonymizer.StartRun();

        Replaced := Anonymizer.Replace(EMailTok, Category::"E-Mail", 80);
        Assert.IsTrue(Replaced.EndsWith('@example.com'), 'The e-mail has another domain.');
        Assert.IsTrue(StrLen(Anonymizer.Replace(EMailTok, Category::"E-Mail", 20)) <= 20, 'The e-mail is longer than the field.');

        Replaced := Anonymizer.Replace(PhoneTok, Category::Phone, 30);
        Assert.AreNotEqual(PhoneTok, Replaced, 'The phone number was not replaced.');
        Assert.AreEqual(DelChr(PhoneTok, '=', '0123456789'), DelChr(Replaced, '=', '0123456789'), 'The shape of the phone number changed.');
        Assert.AreEqual(StrLen(PhoneTok), StrLen(Replaced), 'The length of the phone number changed.');

        Replaced := Anonymizer.Replace(IbanTok, Category::Bank, 50);
        Assert.AreNotEqual(IbanTok, Replaced, 'The IBAN was not replaced.');
        Assert.IsTrue(Replaced.StartsWith('DE'), 'The country of the IBAN changed.');
    end;

    [Test]
    procedure TwoRunsGiveDifferentReplacements()
    var
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        Category: Enum "Repro Kit Field Category";
        First: Text;
    begin
        Anonymizer.StartRun();
        First := Anonymizer.Replace(PersonNameTok, Category::Name, 100);

        Anonymizer.StartRun();

        Assert.AreNotEqual(First, Anonymizer.Replace(PersonNameTok, Category::Name, 100), 'Two runs gave the same replacement.');
    end;

    [Test]
    procedure ExportedFileHasNoRealValues()
    var
        TestPerson: Record "Repro Test Person";
        TestPersonDoc: Record "Repro Test Person Doc";
        TestNamed: Record "Repro Test Named";
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        Manifest: JsonObject;
        Token: JsonToken;
        PersonFile: Text;
        Replaced: Text;
    begin
        Library.ClearData();
        ReproKit := CreatePersonKit('T-ANON');

        Manifest := BuildKit(ReproKit, TempBlob, DataCompression);

        PersonFile := ReadEntry(DataCompression, GetFileName(Database::"Repro Test Person"));
        AssertNoRealValues(PersonFile);
        AssertNoRealValues(ReadEntry(DataCompression, GetFileName(Database::"Repro Test Person Doc")));
        AssertNoRealValues(ReadEntry(DataCompression, GetFileName(Database::"Repro Test Named")));
        Replaced := GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Name));
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("Bill-to Name")), 'The name differs between two tables.');
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("Person Name")), 'The name with a relation to the person differs.');
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test Named", TestNamed.FieldNo("Customer Name")), 'The name differs in the third table.');
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo("Search Name")), 'The search name differs from the name.');
        Assert.AreEqual(
            GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo("E-Mail")),
            GetValue(DataCompression, Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("E-Mail")), 'The e-mail differs between two tables.');
        Assert.AreEqual('P1', GetValue(DataCompression, Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("Person No.")), 'The reference to the person changed.');
        Assert.AreEqual('Plain name', GetValue(DataCompression, Database::"Repro Test Named", TestNamed.FieldNo(Name)), 'A name outside a person table changed.');
        Assert.AreEqual('C0001', GetValue(DataCompression, Database::"Repro Test Named", TestNamed.FieldNo("Contact No.")), 'A contact number changed.');

        Manifest.Get('anonymized', Token);
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'The manifest does not say anonymized.');
        Assert.IsFalse(Manifest.Contains('createdBy'), 'The manifest names the user.');
        Assert.IsTrue(GetAnonymizedFields(Manifest, Database::"Repro Test Person").Contains(TestPerson.FieldNo(Name)), 'The manifest does not list the replaced field.');
        Assert.IsFalse(GetAnonymizedFields(Manifest, Database::"Repro Test Person").Contains(TestPerson.FieldNo("No.")), 'The manifest lists the primary key.');
        DataCompression.CloseZipArchive();
    end;

    [Test]
    procedure TwoExportsGiveDifferentReplacements()
    var
        TestPerson: Record "Repro Test Person";
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        First: Text;
    begin
        Library.ClearData();
        ReproKit := CreatePersonKit('T-ANON');
        BuildKit(ReproKit, TempBlob, DataCompression);
        First := GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Name));
        DataCompression.CloseZipArchive();

        BuildKit(ReproKit, TempBlob, DataCompression);

        Assert.AreNotEqual(First, GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Name)), 'Two files use the same replacement.');
        DataCompression.CloseZipArchive();
    end;

    [Test]
    procedure ExportWithoutAnonymizationKeepsTheValues()
    var
        TestPerson: Record "Repro Test Person";
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        Manifest: JsonObject;
        Token: JsonToken;
    begin
        Library.ClearData();
        ReproKit := CreatePersonKit('T-REAL');
        ReproKit."Anonymize on Export" := false;
        ReproKit.Modify(false);

        Manifest := BuildKit(ReproKit, TempBlob, DataCompression);

        Assert.AreEqual(PersonNameTok, GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Name)), 'The name was replaced.');
        Assert.AreEqual(EMailTok, GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo("E-Mail")), 'The e-mail was replaced.');
        Manifest.Get('anonymized', Token);
        Assert.IsFalse(Token.AsValue().AsBoolean(), 'The manifest says anonymized.');
        Assert.IsTrue(Manifest.Contains('createdBy'), 'The manifest does not name the user.');
        DataCompression.CloseZipArchive();
    end;

    [Test]
    procedure NewKitIsAnonymizedByDefault()
    var
        ReproKit: Record "Repro Kit";
    begin
        ReproKit.Init();

        Assert.IsTrue(ReproKit."Anonymize on Export", 'A new kit exports real data.');
    end;

    [Test]
    procedure RulesKeepAndReplaceSingleFields()
    var
        TestPerson: Record "Repro Test Person";
        TestPersonDoc: Record "Repro Test Person Doc";
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
    begin
        Library.ClearData();
        ReproKit := CreatePersonKit('T-RULE');
        Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo(Name), "Repro Kit Field Action"::Keep);
        Classifier.SetAction(Database::"Repro Test Person Doc", TestPersonDoc.FieldNo(Description), "Repro Kit Field Action"::Replace);

        BuildKit(ReproKit, TempBlob, DataCompression);

        Assert.AreEqual(PersonNameTok, GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Name)), 'The kept field was replaced.');
        Assert.AreNotEqual(PersonNameTok, GetValue(DataCompression, Database::"Repro Test Person Doc", TestPersonDoc.FieldNo("Bill-to Name")), 'The rule for one field kept another field.');
        Assert.AreNotEqual('Call Ada first', GetValue(DataCompression, Database::"Repro Test Person Doc", TestPersonDoc.FieldNo(Description)), 'The field added by a rule was not replaced.');
        DataCompression.CloseZipArchive();
    end;

    [Test]
    procedure RuleIsOnlyStoredWhenItChangesSomething()
    var
        TestPerson: Record "Repro Test Person";
        TestNamed: Record "Repro Test Named";
        FieldRule: Record "Repro Kit Field Rule";
        TempPersonalField: Record "Repro Kit Personal Field" temporary;
    begin
        Library.ClearData();

        Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo(Name), "Repro Kit Field Action"::Keep);
        Assert.IsTrue(FieldRule.Get(Database::"Repro Test Person", TestPerson.FieldNo(Name)), 'The keep rule is missing.');
        Classifier.GetFields(Database::"Repro Test Person", TempPersonalField);
        TempPersonalField.Get(Database::"Repro Test Person", TestPerson.FieldNo(Name));
        Assert.AreEqual(TempPersonalField.Action::Keep, TempPersonalField.Action, 'The keep rule does not win over the field name.');

        Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo(Name), "Repro Kit Field Action"::Replace);
        Assert.IsFalse(FieldRule.Get(Database::"Repro Test Person", TestPerson.FieldNo(Name)), 'A rule that repeats the default was stored.');

        Classifier.SetAction(Database::"Repro Test Named", TestNamed.FieldNo(Name), "Repro Kit Field Action"::Keep);
        Assert.IsFalse(FieldRule.Get(Database::"Repro Test Named", TestNamed.FieldNo(Name)), 'A keep rule for a field that stays anyway was stored.');
    end;

    [Test]
    procedure KeyAndRelationFieldsCannotGetARule()
    var
        TestPerson: Record "Repro Test Person";
    begin
        Library.ClearData();

        asserterror Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo("No."), "Repro Kit Field Action"::Replace);
        Assert.ExpectedError('cannot be replaced');

        asserterror Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo("Header Code"), "Repro Kit Field Action"::Replace);
        Assert.ExpectedError('cannot be replaced');
    end;

    [Test]
    procedure FileWithoutAnonymizationWarns()
    var
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Manifest: JsonObject;
    begin
        Library.ClearData();
        Manifest.ReadFrom('{"formatVersion":"1","kitCode":"T-WARN","tables":[]}');

        Compatibility.Check(Manifest, CheckLines);

        Assert.IsFalse(Compatibility.HasBlockingLines(CheckLines), 'A file that is not anonymized was blocked.');
        Assert.AreEqual(1, CheckLines.Count(), 'A file that is not anonymized does not warn.');
        CheckLines.FindFirst();
        Assert.IsTrue(CheckLines.Description.Contains('not anonymized'), 'Wrong warning.');

        Manifest.ReadFrom('{"formatVersion":"1","kitCode":"T-WARN","anonymized":true,"tables":[]}');
        Compatibility.Check(Manifest, CheckLines);
        Assert.AreEqual(0, CheckLines.Count(), 'An anonymized file warns.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure AnonymizedKitImportsWithItsReferences()
    var
        TestPerson: Record "Repro Test Person";
        TestPersonDoc: Record "Repro Test Person Doc";
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ImportedKit: Record "Repro Kit";
        Exporter: Codeunit "Repro Kit Exporter";
        Importer: Codeunit "Repro Kit Importer";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        TempBlob: Codeunit "Temp Blob";
        TargetRef: RecordRef;
        InStr: InStream;
        ImportedName: Text;
    begin
        Cleanup();
        ReproKit := CreatePersonKit('TEST-ANON');
        TestPerson.Get('P1');
        TestPersonDoc.Get('D1');
        Exporter.BuildKit(ReproKit, TempBlob);

        TempBlob.CreateInStream(InStr);
        Importer.Open(InStr);
        Importer.Import(ImportedKit);
        Importer.Close();

        Assert.IsTrue(ImportedKit.Anonymized, 'The imported kit is not marked as anonymized.');
        TargetRef.Open(Database::"Repro Test Person", false, ImportedKit."Company Name");
        Assert.IsTrue(TargetRef.GetBySystemId(TestPerson.SystemId), 'The person is missing in the new company.');
        ImportedName := Format(TargetRef.Field(TestPerson.FieldNo(Name)).Value());
        Assert.IsTrue(ImportedName.StartsWith('ANON-'), 'The real name arrived in the new company.');
        Assert.AreEqual('P1', Format(TargetRef.Field(TestPerson.FieldNo("No.")).Value()), 'The number of the person changed.');
        Assert.AreEqual('H1', Format(TargetRef.Field(TestPerson.FieldNo("Header Code")).Value()), 'The reference of the person changed.');
        TargetRef.Close();
        TargetRef.Open(Database::"Repro Test Person Doc", false, ImportedKit."Company Name");
        Assert.IsTrue(TargetRef.GetBySystemId(TestPersonDoc.SystemId), 'The document is missing in the new company.');
        Assert.AreEqual('P1', Format(TargetRef.Field(TestPersonDoc.FieldNo("Person No.")).Value()), 'The document lost its person.');
        Assert.AreEqual(ImportedName, Format(TargetRef.Field(TestPersonDoc.FieldNo("Bill-to Name")).Value()), 'The name differs between person and document.');
        TargetRef.Close();

        ReproKitMgt.DeleteCompany(ImportedKit);

        Assert.IsFalse(Company.Get('REPRO-TEST-ANON'), 'The company still exists.');
        Cleanup();
    end;

    local procedure CreatePersonKit(KitCode: Code[20]): Record "Repro Kit"
    var
        TestPerson: Record "Repro Test Person";
        TestPersonDoc: Record "Repro Test Person Doc";
        TestNamed: Record "Repro Test Named";
    begin
        Library.CreateHeader('H1');
        TestNamed.Init();
        TestNamed.Code := 'N1';
        TestNamed.Name := 'Plain name';
        TestNamed."Customer Name" := PersonNameTok;
        TestNamed."Contact No." := 'C0001';
        TestNamed.Insert(false);
        TestPerson.Init();
        TestPerson."No." := 'P1';
        TestPerson.Name := PersonNameTok;
        TestPerson."Search Name" := UpperCase(PersonNameTok);
        TestPerson.Address := AddressTok;
        TestPerson."E-Mail" := EMailTok;
        TestPerson."ABC E-MailXYZ" := 'second@example.test';
        TestPerson."Phone No." := PhoneTok;
        TestPerson.IBAN := IbanTok;
        TestPerson."Header Code" := 'H1';
        TestPerson.Insert(false);
        TestPersonDoc.Init();
        TestPersonDoc."No." := 'D1';
        TestPersonDoc."Person No." := 'P1';
        TestPersonDoc."Bill-to Name" := PersonNameTok;
        TestPersonDoc."Person Name" := PersonNameTok;
        TestPersonDoc."E-Mail" := EMailTok;
        TestPersonDoc."Named Code" := 'N1';
        TestPersonDoc.Description := 'Call Ada first';
        TestPersonDoc.Insert(false);
        exit(Library.CreateKit(KitCode, TestPersonDoc, 0));
    end;

    local procedure BuildKit(var ReproKit: Record "Repro Kit"; var TempBlob: Codeunit "Temp Blob"; var DataCompression: Codeunit "Data Compression") Manifest: JsonObject
    var
        Exporter: Codeunit "Repro Kit Exporter";
        InStr: InStream;
    begin
        Clear(TempBlob);
        Exporter.BuildKit(ReproKit, TempBlob);
        TempBlob.CreateInStream(InStr);
        DataCompression.OpenZipArchive(InStr, false);
        Manifest.ReadFrom(ReadEntry(DataCompression, 'manifest.json'));
    end;

    local procedure AssertCategory(var TempPersonalField: Record "Repro Kit Personal Field" temporary; FieldNo: Integer; Category: Enum "Repro Kit Field Category")
    begin
        TempPersonalField.SetRange("Field No.", FieldNo);
        Assert.IsTrue(TempPersonalField.FindFirst(), StrSubstNo('The field %1 is no candidate.', FieldNo));
        TempPersonalField.SetRange("Field No.");
        Assert.AreEqual(Category, TempPersonalField.Category, StrSubstNo('Wrong category of the field %1.', FieldNo));
        Assert.AreEqual(TempPersonalField.Action::Replace, TempPersonalField.Action, StrSubstNo('The field %1 is not replaced.', FieldNo));
    end;

    local procedure AssertNoRealValues(FileText: Text)
    begin
        Assert.IsFalse(FileText.Contains(PersonNameTok), 'The file contains the real name.');
        Assert.IsFalse(FileText.Contains(UpperCase(PersonNameTok)), 'The file contains the real search name.');
        Assert.IsFalse(FileText.Contains(AddressTok), 'The file contains the real address.');
        Assert.IsFalse(FileText.Contains(EMailTok), 'The file contains the real e-mail.');
        Assert.IsFalse(FileText.Contains('second@example.test'), 'The file contains the second e-mail.');
        Assert.IsFalse(FileText.Contains(PhoneTok), 'The file contains the real phone number.');
        Assert.IsFalse(FileText.Contains(IbanTok), 'The file contains the real IBAN.');
    end;

    local procedure GetFileName(TableID: Integer): Text
    begin
        exit(StrSubstNo('tables/%1.json', TableID));
    end;

    local procedure GetValue(var DataCompression: Codeunit "Data Compression"; TableID: Integer; FieldNo: Integer): Text
    var
        RecordsJson: JsonArray;
        RecordToken: JsonToken;
        ValueToken: JsonToken;
    begin
        RecordsJson.ReadFrom(ReadEntry(DataCompression, GetFileName(TableID)));
        RecordsJson.Get(0, RecordToken);
        RecordToken.AsObject().Get(Format(FieldNo), ValueToken);
        exit(ValueToken.AsValue().AsText());
    end;

    local procedure GetAnonymizedFields(Manifest: JsonObject; TableID: Integer) FieldNos: List of [Integer]
    var
        TablesToken: JsonToken;
        TableToken: JsonToken;
        IdToken: JsonToken;
        FieldsToken: JsonToken;
        FieldToken: JsonToken;
    begin
        Manifest.Get('tables', TablesToken);
        foreach TableToken in TablesToken.AsArray() do begin
            TableToken.AsObject().Get('id', IdToken);
            if IdToken.AsValue().AsInteger() = TableID then begin
                TableToken.AsObject().Get('anonymizedFields', FieldsToken);
                foreach FieldToken in FieldsToken.AsArray() do
                    FieldNos.Add(FieldToken.AsValue().AsInteger());
            end;
        end;
    end;

    local procedure ReadEntry(var DataCompression: Codeunit "Data Compression"; EntryName: Text) Content: Text
    var
        TempBlob: Codeunit "Temp Blob";
        OutStr: OutStream;
        InStr: InStream;
    begin
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        DataCompression.ExtractEntry(EntryName, OutStr);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
        InStr.ReadText(Content);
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
