namespace ReproKit.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Sales.Receivables;
using ReproKit;
using System.Environment;
using System.IO;
using System.Security.User;
using System.TestLibraries.Utilities;
using System.Upgrade;
using System.Utilities;

codeunit 98621 "Repro Anonymizer Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";
        Classifier: Codeunit "Repro Kit Field Classifier";
        Json: Codeunit "Repro Kit Json";
        PersonNameTok: Label 'Ada Example', Locked = true;
        AddressTok: Label 'Example Road 12', Locked = true;
        EMailTok: Label 'ada@example.test', Locked = true;
        PhoneTok: Label '+49 30 1234-56', Locked = true;
        IbanTok: Label 'DE02120300000000202051', Locked = true;
        IdentityNoTok: Label 'RSSMRA85T10A562S', Locked = true;
        UserNameTok: Label 'ADA.EXAMPLE', Locked = true;
        SubstituteTok: Label 'BOB.EXAMPLE', Locked = true;
        NotesTok: Label 'Ada Example prefers a call in the morning.', Locked = true;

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
        AssertCategory(TempPersonalField, TestPerson.FieldNo(Notes), TempPersonalField.Category::Blob);
    end;

    [Test]
    procedure UserNamesAreFoundInKeysAndReferences()
    var
        TestUserSetup: Record "Repro Test User Setup";
        TestUserDoc: Record "Repro Test User Doc";
        TempSetupField: Record "Repro Kit Personal Field" temporary;
        TempDocField: Record "Repro Kit Personal Field" temporary;
    begin
        Library.ClearData();

        Classifier.GetFields(Database::"Repro Test User Setup", TempSetupField);
        Classifier.GetFields(Database::"Repro Test User Doc", TempDocField);

        AssertCategory(TempSetupField, TestUserSetup.FieldNo("User ID"), TempSetupField.Category::"User Name");
        AssertCategory(TempSetupField, TestUserSetup.FieldNo(Substitute), TempSetupField.Category::"User Name");
        AssertCategory(TempDocField, TestUserDoc.FieldNo("User ID"), TempDocField.Category::"User Name");
        AssertCategory(TempDocField, TestUserDoc.FieldNo("Assigned User ID"), TempDocField.Category::"User Name");
        AssertCategory(TempDocField, TestUserDoc.FieldNo("Posted By"), TempDocField.Category::"User Name");
        AssertCategory(TempDocField, TestUserDoc.FieldNo("Created By User ID"), TempDocField.Category::"User Name");
        Assert.IsTrue(TempDocField.Get(Database::"Repro Test User Doc", TestUserDoc.FieldNo("Device ID")), 'The device id is no candidate.');
        Assert.AreEqual(TempDocField.Action::" ", TempDocField.Action, 'An id that is no user name is replaced.');
        Assert.IsFalse(TempDocField.Get(Database::"Repro Test User Doc", TestUserDoc.FieldNo("No.")), 'A primary key without a user name can be replaced.');
    end;

    [Test]
    procedure UserNamesAreFoundThroughChainsAndCircles()
    var
        TestUserLink: Record "Repro Test User Link";
        TempLinkField: Record "Repro Kit Personal Field" temporary;
    begin
        // The fields are checked in the order of their numbers, so the search starts at "Link 1", the head of the longest chain,
        // and inside the circle at "Loop B". The answer must be the same as for a search that starts next to the user setup.
        Library.ClearData();

        Classifier.GetFields(Database::"Repro Test User Link", TempLinkField);

        AssertCategory(TempLinkField, TestUserLink.FieldNo("Link 4"), TempLinkField.Category::"User Name");
        AssertCategory(TempLinkField, TestUserLink.FieldNo("Link 3"), TempLinkField.Category::"User Name");
        AssertCategory(TempLinkField, TestUserLink.FieldNo("Link 2"), TempLinkField.Category::"User Name");
        AssertCategory(TempLinkField, TestUserLink.FieldNo("Link 1"), TempLinkField.Category::"User Name");
        AssertCategory(TempLinkField, TestUserLink.FieldNo("Loop B"), TempLinkField.Category::"User Name");
        AssertCategory(TempLinkField, TestUserLink.FieldNo("Loop A"), TempLinkField.Category::"User Name");
        Assert.IsTrue(TempLinkField.Get(Database::"Repro Test User Link", TestUserLink.FieldNo("Team Code")), 'The team code is no candidate.');
        Assert.AreEqual(TempLinkField.Action::" ", TempLinkField.Action, 'A code that is no user name is replaced.');
    end;

    [Test]
    procedure RelationWithoutFieldPointsToTheFirstKeyField()
    var
        TestUserLink: Record "Repro Test User Link";
        TempLinkField: Record "Repro Kit Personal Field" temporary;
    begin
        // The key of the team starts with the user name, although the team code has the lower field number.
        // The test holds the behavior. It passed before the first key field was read from the key,
        // because the platform names the field of this relation itself.
        Library.ClearData();

        Classifier.GetFields(Database::"Repro Test User Link", TempLinkField);

        AssertCategory(TempLinkField, TestUserLink.FieldNo("Team Member"), TempLinkField.Category::"User Name");
    end;

    [Test]
    procedure StandardUserFieldsAndGLDescriptionAreReplaced()
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        GLEntry: Record "G/L Entry";
        UserSetup: Record "User Setup";
        TempLedgerField: Record "Repro Kit Personal Field" temporary;
        TempGLField: Record "Repro Kit Personal Field" temporary;
        TempSetupField: Record "Repro Kit Personal Field" temporary;
    begin
        // Metadata only: no record of a standard table is read or written.
        Classifier.GetFields(Database::"Cust. Ledger Entry", TempLedgerField);
        Classifier.GetFields(Database::"G/L Entry", TempGLField);
        Classifier.GetFields(Database::"User Setup", TempSetupField);

        AssertCategory(TempLedgerField, CustLedgerEntry.FieldNo("User ID"), TempLedgerField.Category::"User Name");
        AssertCategory(TempGLField, GLEntry.FieldNo("User ID"), TempGLField.Category::"User Name");
        AssertCategory(TempGLField, GLEntry.FieldNo(Description), TempGLField.Category::Rule);
        AssertCategory(TempSetupField, UserSetup.FieldNo("User ID"), TempSetupField.Category::"User Name");
    end;

    [Test]
    procedure LinkedUserFieldCannotBeKeptAlone()
    var
        TestUserSetup: Record "Repro Test User Setup";
        TestUserDoc: Record "Repro Test User Doc";
        FieldRule: Record "Repro Kit Field Rule";
    begin
        Library.ClearData();

        asserterror Classifier.SetAction(Database::"Repro Test User Setup", TestUserSetup.FieldNo("User ID"), "Repro Kit Field Action"::Keep);
        Assert.ExpectedError('replaced together');

        asserterror Classifier.SetAction(Database::"Repro Test User Doc", TestUserDoc.FieldNo("Assigned User ID"), "Repro Kit Field Action"::Keep);
        Assert.ExpectedError('replaced together');

        Classifier.SetAction(Database::"Repro Test User Doc", TestUserDoc.FieldNo("User ID"), "Repro Kit Field Action"::Keep);
        Assert.IsTrue(FieldRule.Get(Database::"Repro Test User Doc", TestUserDoc.FieldNo("User ID")), 'A user name outside keys and references cannot be kept.');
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
        Assert.AreEqual(Replaced, Anonymizer.Replace(EMailTok, Category::"E-Mail", 30), 'The e-mail differs between a long and a short field.');
        Assert.AreEqual(UpperCase(Replaced), Anonymizer.Replace(UpperCase(EMailTok), Category::"E-Mail", 80), 'The e-mail of a Code field is not upper case.');

        Replaced := Anonymizer.Replace(PhoneTok, Category::Phone, 30);
        Assert.AreNotEqual(PhoneTok, Replaced, 'The phone number was not replaced.');
        Assert.AreEqual(DelChr(PhoneTok, '=', '0123456789'), DelChr(Replaced, '=', '0123456789'), 'The shape of the phone number changed.');
        Assert.AreEqual(StrLen(PhoneTok), StrLen(Replaced), 'The length of the phone number changed.');

        Replaced := Anonymizer.Replace(IbanTok, Category::Bank, 50);
        Assert.AreNotEqual(IbanTok, Replaced, 'The IBAN was not replaced.');
        Assert.IsTrue(Replaced.StartsWith('DE'), 'The country of the IBAN changed.');
    end;

    [Test]
    procedure LettersInIdentityAndPhoneNumbersAreReplaced()
    var
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        Category: Enum "Repro Kit Field Category";
        Replaced: Text;
    begin
        Anonymizer.StartRun();

        Replaced := Anonymizer.Replace(IdentityNoTok, Category::"Identity Number", 30);
        Assert.IsFalse(Replaced.Contains('RSSMRA'), 'The letters of the identity number stayed.');
        Assert.AreEqual(GetShape(IdentityNoTok), GetShape(Replaced), 'The shape of the identity number changed.');

        Replaced := Anonymizer.Replace('ask for Ada Example', Category::Phone, 30);
        Assert.IsFalse(Replaced.Contains('Example'), 'A name in a phone field stayed.');
        Assert.AreEqual(GetShape('ask for Ada Example'), GetShape(Replaced), 'The shape of the text in the phone field changed.');
    end;

    [Test]
    procedure UserNameReplacementDoesNotDependOnTheLength()
    var
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        Category: Enum "Repro Kit Field Category";
        Replaced: Text;
    begin
        Anonymizer.StartRun();

        Replaced := Anonymizer.Replace('AB', Category::"User Name", 50);

        Assert.IsTrue(Replaced.StartsWith('ANON-'), 'The replacement is not marked.');
        Assert.AreEqual(17, StrLen(Replaced), 'A short user name got a short replacement. Two of them could collide in a key.');
        Assert.AreEqual(Replaced, Anonymizer.Replace('ab', Category::"User Name", 65), 'The same user got two replacements.');
        Assert.AreNotEqual(Replaced, Anonymizer.Replace('AC', Category::"User Name", 50), 'Two users got the same replacement.');
    end;

    [Test]
    procedure ShortUserFieldsStillTellUsersApart()
    var
        Anonymizer: Codeunit "Repro Kit Anonymizer";
        Category: Enum "Repro Kit Field Category";
        Replaced: Text;
    begin
        // The prefix would fill a field of five characters: every user would get the same replacement.
        Anonymizer.StartRun();

        Replaced := Anonymizer.Replace('ADA', Category::"User Name", 5);

        Assert.AreEqual(5, StrLen(Replaced), 'The replacement does not fit into a field of 5 characters.');
        Assert.AreNotEqual('ANON-', Replaced, 'The prefix used up the short field.');
        Assert.AreNotEqual(Replaced, Anonymizer.Replace('BOB', Category::"User Name", 5), 'Two users got the same replacement in a field of 5 characters.');
        Assert.AreEqual(Replaced, Anonymizer.Replace('ada', Category::"User Name", 5), 'The same user got two replacements.');

        Replaced := Anonymizer.Replace('ADA', Category::"User Name", 10);

        Assert.AreEqual(10, StrLen(Replaced), 'The replacement does not use the 10 characters of the field.');
        Assert.IsFalse(Replaced.StartsWith('ANON-'), 'The prefix takes half of a field of 10 characters.');
        Assert.AreEqual(17, StrLen(Anonymizer.Replace('ADA', Category::"User Name", 17)), 'A field of 17 characters has room for the marked replacement.');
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

    [Test]
    procedure UserNameIsReplacedTheSameWayInKeyAndReferences()
    var
        TestUserSetup: Record "Repro Test User Setup";
        TestUserDoc: Record "Repro Test User Doc";
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        SetupFile: Text;
        DocFile: Text;
        Replaced: Text;
    begin
        Library.ClearData();
        ReproKit := CreateUserKit('T-USER');

        BuildKit(ReproKit, TempBlob, DataCompression);

        SetupFile := ReadEntry(DataCompression, GetFileName(Database::"Repro Test User Setup"));
        DocFile := ReadEntry(DataCompression, GetFileName(Database::"Repro Test User Doc"));
        Assert.IsFalse(SetupFile.Contains(UserNameTok), 'The user setup in the file has the real user name.');
        Assert.IsFalse(SetupFile.Contains(SubstituteTok), 'The user setup in the file has the real substitute.');
        Assert.IsFalse(DocFile.Contains(UserNameTok), 'The document in the file has the real user name.');
        Replaced := GetValue(DataCompression, Database::"Repro Test User Doc", TestUserDoc.FieldNo("User ID"));
        Assert.IsTrue(Replaced.StartsWith('ANON-'), 'The user name was not replaced.');
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test User Doc", TestUserDoc.FieldNo("Assigned User ID")), 'The reference to the user setup got another replacement.');
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test User Doc", TestUserDoc.FieldNo("Posted By")), 'The second reference to the user setup got another replacement.');
        Assert.AreEqual(Replaced, GetValue(DataCompression, Database::"Repro Test User Doc", TestUserDoc.FieldNo("Created By User ID")), 'The user name without a relation got another replacement.');
        Assert.IsTrue(SetupFile.Contains(StrSubstNo('"%1":"%2"', TestUserSetup.FieldNo("User ID"), Replaced)), 'The key of the user setup got another replacement.');
        Assert.AreEqual('SCANNER-7', GetValue(DataCompression, Database::"Repro Test User Doc", TestUserDoc.FieldNo("Device ID")), 'An id that is no user name changed.');
        Assert.AreEqual('U1', GetValue(DataCompression, Database::"Repro Test User Doc", TestUserDoc.FieldNo("No.")), 'A key without a user name changed.');
        DataCompression.CloseZipArchive();
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure ReplacedUserNameStillLinksTheRecordsAfterImport()
    var
        TestUserSetup: Record "Repro Test User Setup";
        TestUserDoc: Record "Repro Test User Doc";
        ReproKit: Record "Repro Kit";
        ImportedKit: Record "Repro Kit";
        Exporter: Codeunit "Repro Kit Exporter";
        Importer: Codeunit "Repro Kit Importer";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        TempBlob: Codeunit "Temp Blob";
        TargetRef: RecordRef;
        InStr: InStream;
        AssignedUser: Text;
        Substitute: Text;
    begin
        Cleanup();
        ReproKit := CreateUserKit('TEST-USER');
        Assert.IsTrue(TestUserSetup.Get(UserNameTok), 'The user setup of the test is missing.');
        Exporter.BuildKit(ReproKit, TempBlob);

        TempBlob.CreateInStream(InStr);
        Importer.Open(InStr);
        Importer.Import(ImportedKit);
        Importer.Close();

        TargetRef.Open(Database::"Repro Test User Doc", false, ImportedKit."Company Name");
        Assert.IsTrue(TargetRef.FindFirst(), 'The document is missing in the new company.');
        AssignedUser := Format(TargetRef.Field(TestUserDoc.FieldNo("Assigned User ID")).Value());
        Assert.IsTrue(AssignedUser.StartsWith('ANON-'), 'The real user name arrived in the new company.');
        TargetRef.Close();
        TargetRef.Open(Database::"Repro Test User Setup", false, ImportedKit."Company Name");
        Assert.AreEqual(2, TargetRef.Count(), 'Wrong number of user setups in the new company.');
        Assert.IsTrue(TargetRef.GetBySystemId(TestUserSetup.SystemId), 'The user setup is missing in the new company.');
        Assert.AreEqual(AssignedUser, Format(TargetRef.Field(TestUserSetup.FieldNo("User ID")).Value()), 'The document points to a user setup that does not exist.');
        Substitute := Format(TargetRef.Field(TestUserSetup.FieldNo(Substitute)).Value());
        TargetRef.Field(TestUserSetup.FieldNo("User ID")).SetRange(Substitute);
        Assert.IsFalse(TargetRef.IsEmpty(), 'The substitute of the user setup does not exist in the new company.');
        TargetRef.Close();
        Assert.AreNotEqual('', ImportedKit."Source Company Name", 'The imported kit has no source company.');
        Assert.AreNotEqual(CompanyName(), ImportedKit."Source Company Name", 'The name of the source company arrived with an anonymized file.');

        ReproKitMgt.DeleteCompany(ImportedKit);
        Cleanup();
    end;

    [Test]
    procedure BlobIsLeftEmptyUnlessARuleKeepsIt()
    var
        TestPerson: Record "Repro Test Person";
        ReproKit: Record "Repro Kit";
        CheckLines: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Exporter: Codeunit "Repro Kit Exporter";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        Manifest: JsonObject;
    begin
        Library.ClearData();
        ReproKit := CreatePersonKit('T-BLOB');
        SetNotes('P1', NotesTok);

        Manifest := BuildKit(ReproKit, TempBlob, DataCompression);

        Assert.AreEqual('', GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Notes)), 'The content of a BLOB reached an anonymized file.');
        Assert.IsTrue(GetAnonymizedFields(Manifest, Database::"Repro Test Person").Contains(TestPerson.FieldNo(Notes)), 'The manifest does not list the BLOB as replaced.');
        Assert.AreEqual(0, GetFieldNos(Manifest, Database::"Repro Test Person", 'keptFields').Count(), 'The manifest names kept fields although there is no rule.');
        DataCompression.CloseZipArchive();

        Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo(Notes), "Repro Kit Field Action"::Keep);
        Manifest := BuildKit(ReproKit, TempBlob, DataCompression);

        Assert.AreNotEqual('', GetValue(DataCompression, Database::"Repro Test Person", TestPerson.FieldNo(Notes)), 'A kept BLOB is empty.');
        Assert.IsTrue(GetFieldNos(Manifest, Database::"Repro Test Person", 'keptFields').Contains(TestPerson.FieldNo(Notes)), 'The manifest does not name the kept field.');
        DataCompression.CloseZipArchive();
        Exporter.BuildKit(ReproKit, TempBlob);
        Assert.AreEqual(1, Exporter.GetKeptFieldCount(), 'The exporter does not count the kept field.');

        Compatibility.Check(Manifest, CheckLines);
        CheckLines.SetFilter(Description, '*keep their real values*');
        Assert.AreEqual(1, CheckLines.Count(), 'The import check does not warn about kept fields.');
        Assert.IsTrue(CheckLines.FindFirst(), 'The warning about kept fields is missing.');
        Assert.IsTrue(CheckLines.Description.Contains('Notes'), 'The warning does not name the kept field.');
        Assert.AreEqual(CheckLines.Severity::Warning, CheckLines.Severity, 'A kept field blocks the import.');
    end;

    [Test]
    procedure AnonymizedManifestHasNoFreeText()
    var
        ReproKit: Record "Repro Kit";
        DataCompression: Codeunit "Data Compression";
        TempBlob: Codeunit "Temp Blob";
        Manifest: JsonObject;
    begin
        Library.ClearData();
        ReproKit := CreatePersonKit('T-MANI');
        ReproKit.Description := 'Order of Ada Example';
        ReproKit.Modify(false);

        Manifest := BuildKit(ReproKit, TempBlob, DataCompression);
        DataCompression.CloseZipArchive();

        Assert.AreEqual('', Json.GetText(Manifest, 'description'), 'The description reached an anonymized file.');
        Assert.AreEqual('', Json.GetText(Manifest, 'rootFilter'), 'The root filter reached an anonymized file.');
        Assert.AreNotEqual('', Json.GetText(Manifest, 'sourceCompany'), 'The manifest has no source company.');
        Assert.AreNotEqual(CompanyName(), Json.GetText(Manifest, 'sourceCompany'), 'The name of the company reached an anonymized file.');

        ReproKit."Anonymize on Export" := false;
        ReproKit.Modify(false);
        Manifest := BuildKit(ReproKit, TempBlob, DataCompression);
        DataCompression.CloseZipArchive();

        Assert.AreEqual('Order of Ada Example', Json.GetText(Manifest, 'description'), 'The description is missing in a file that is not anonymized.');
        Assert.AreNotEqual('', Json.GetText(Manifest, 'rootFilter'), 'The root filter is missing in a file that is not anonymized.');
        Assert.AreEqual(CompanyName(), Json.GetText(Manifest, 'sourceCompany'), 'Wrong source company in a file that is not anonymized.');
    end;

    [Test]
    procedure UpgradeFromBeforeAnonymizationSwitchesItOn()
    var
        ReproKit: Record "Repro Kit";
        ReproKitUpgrade: Codeunit "Repro Kit Upgrade";
        TagCode: Code[250];
    begin
        Library.ClearData();
        CreateKitWithoutAnonymization('T-UPG');
        TagCode := GetNewUpgradeTag();

        ReproKitUpgrade.SwitchOnAnonymization(TagCode, Version.Create(0, 1, 0, 0));

        // The tag is removed before the checks, so it does not stay when a check fails.
        RemoveUpgradeTag(TagCode);
        Assert.IsTrue(ReproKit.Get('T-UPG'), 'The kit is missing.');
        Assert.IsTrue(ReproKit."Anonymize on Export", 'A kit from before version 0.2 still exports real data.');
    end;

    [Test]
    procedure UpgradeDoesNotSwitchAnonymizationOnAgain()
    var
        ReproKit: Record "Repro Kit";
        ReproKitUpgrade: Codeunit "Repro Kit Upgrade";
        UpgradeTag: Codeunit "Upgrade Tag";
        TagCode: Code[250];
        HasTag: Boolean;
        KitFound: Boolean;
        AnonymizeAfterUpgrade: Boolean;
    begin
        // Version 0.2.0.0 ran the step without an upgrade tag. A kit that was switched off there on purpose stays off.
        Library.ClearData();
        CreateKitWithoutAnonymization('T-UPG');
        TagCode := GetNewUpgradeTag();

        ReproKitUpgrade.SwitchOnAnonymization(TagCode, Version.Create(0, 2, 0, 0));
        HasTag := UpgradeTag.HasDatabaseUpgradeTag(TagCode);
        KitFound := ReproKit.Get('T-UPG');
        AnonymizeAfterUpgrade := ReproKit."Anonymize on Export";
        ReproKitUpgrade.SwitchOnAnonymization(TagCode, Version.Create(0, 1, 0, 0));

        // The tag is removed before the checks, so it does not stay when a check fails.
        RemoveUpgradeTag(TagCode);
        Assert.IsTrue(HasTag, 'The upgrade tag was not set.');
        Assert.IsTrue(KitFound, 'The kit is missing.');
        Assert.IsFalse(AnonymizeAfterUpgrade, 'The upgrade from version 0.2.0.0 switched the anonymization on again.');
        Assert.IsTrue(ReproKit.Get('T-UPG'), 'The kit is missing.');
        Assert.IsFalse(ReproKit."Anonymize on Export", 'The step ran although its upgrade tag is set.');
    end;

    local procedure CreateKitWithoutAnonymization(KitCode: Code[20])
    var
        ReproKit: Record "Repro Kit";
    begin
        ReproKit := Library.CreateKit(KitCode, Library.CreateHeader('H1'), 0);
        ReproKit."Anonymize on Export" := false;
        ReproKit.Modify(false);
    end;

    local procedure GetNewUpgradeTag(): Code[250]
    begin
        exit(CopyStr('REPRO-TEST-' + Format(CreateGuid(), 0, 4), 1, 250));
    end;

    // The tag of a test must not stay in the database.
    local procedure RemoveUpgradeTag(TagCode: Code[250])
    var
        UpgradeTagsRef: RecordRef;
    begin
        // The table "Upgrade Tags" of the system application is internal, so it is opened by its number. Field 1 is the tag.
        UpgradeTagsRef.Open(9999);
        UpgradeTagsRef.Field(1).SetRange(TagCode);
        UpgradeTagsRef.DeleteAll(false);
    end;

    local procedure CreateUserKit(KitCode: Code[20]): Record "Repro Kit"
    var
        TestUserSetup: Record "Repro Test User Setup";
        TestUserDoc: Record "Repro Test User Doc";
    begin
        TestUserSetup.Init();
        TestUserSetup."User ID" := SubstituteTok;
        TestUserSetup.Insert(false);
        TestUserSetup.Init();
        TestUserSetup."User ID" := UserNameTok;
        TestUserSetup.Substitute := SubstituteTok;
        TestUserSetup.Insert(false);
        TestUserDoc.Init();
        TestUserDoc."No." := 'U1';
        TestUserDoc."User ID" := UserNameTok;
        TestUserDoc."Assigned User ID" := UserNameTok;
        TestUserDoc."Posted By" := UserNameTok;
        TestUserDoc."Created By User ID" := UserNameTok;
        TestUserDoc."Device ID" := 'SCANNER-7';
        TestUserDoc.Insert(false);
        exit(Library.CreateKit(KitCode, TestUserDoc, 0));
    end;

    local procedure SetNotes(PersonNo: Code[20]; Notes: Text)
    var
        TestPerson: Record "Repro Test Person";
        OutStr: OutStream;
    begin
        Assert.IsTrue(TestPerson.Get(PersonNo), 'The person of the test is missing.');
        TestPerson.Notes.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(Notes);
        TestPerson.Modify(false);
    end;

    local procedure GetShape(Value: Text) Shape: Text
    var
        Index: Integer;
    begin
        for Index := 1 to StrLen(Value) do
            case true of
                Value[Index] in ['0' .. '9']:
                    Shape += '9';
                Value[Index] in ['A' .. 'Z']:
                    Shape += 'A';
                Value[Index] in ['a' .. 'z']:
                    Shape += 'a';
                else
                    Shape += CopyStr(Value, Index, 1);
            end;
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

    local procedure GetAnonymizedFields(Manifest: JsonObject; TableID: Integer): List of [Integer]
    begin
        exit(GetFieldNos(Manifest, TableID, 'anonymizedFields'));
    end;

    local procedure GetFieldNos(Manifest: JsonObject; TableID: Integer; PropertyName: Text) FieldNos: List of [Integer]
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
                TableToken.AsObject().Get(PropertyName, FieldsToken);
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
    begin
        Library.RemoveTestKit('TEST-ANON');
        Library.RemoveTestKit('TEST-USER');
        Library.ClearData();
        Commit();
    end;
}
