namespace ReproKit.Test;

using ReproKit;
using System.Environment;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Utilities;

// The test runner starts the permissions mock before every test and stops it afterwards, also with TestPermissions = Disabled.
codeunit 98635 "Repro Permission Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";
        PermissionsMock: Codeunit "Permissions Mock";
        RulesCanBeChanged: Boolean;

    [Test]
    procedure CollectSetWritesAKitFile()
    var
        TestPerson: Record "Repro Test Person";
        FieldRule: Record "Repro Kit Field Rule";
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        Classifier: Codeunit "Repro Kit Field Classifier";
        Exporter: Codeunit "Repro Kit Exporter";
        TempBlob: Codeunit "Temp Blob";
    begin
        Library.ClearData();
        TestPerson := CreatePerson();
        Classifier.SetAction(Database::"Repro Test Person", TestPerson.FieldNo(Name), "Repro Kit Field Action"::Keep);
        LowerPermissions('Repro Kit - Collect', 'Repro Test Tables');
        ReproKit := Library.CreateKit('T1', TestPerson, 0);

        Exporter.BuildKit(ReproKit, TempBlob);

        Assert.IsTrue(TempBlob.HasValue(), 'No kit file was written.');
        Assert.IsTrue(ReproKitTable.Get('T1', Database::"Repro Test Person"), 'The table of the root record is not in the table list.');
        Assert.AreEqual(1, Exporter.GetKeptFieldCount(), 'The keep rule was not read.');
        Assert.IsTrue(FieldRule.ReadPermission(), 'The rules cannot be read.');
        Assert.IsFalse(FieldRule.WritePermission(), 'The rules can be changed.');
    end;

    [Test]
    procedure FullSetChecksAKitFile()
    var
        TestPerson: Record "Repro Test Person";
        ReproKit: Record "Repro Kit";
        TempCheckLine: Record "Repro Kit Check Line" temporary;
        Compatibility: Codeunit "Repro Kit Compatibility";
        Exporter: Codeunit "Repro Kit Exporter";
        Importer: Codeunit "Repro Kit Importer";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        Library.ClearData();
        TestPerson := CreatePerson();
        LowerPermissions('Repro Kit', 'Repro Test Tables');
        // Without the company permissions the check reports that the file cannot be imported.
        PermissionsMock.Assign('Repro Test Company');
        ReproKit := Library.CreateKit('T1', TestPerson, 0);
        Exporter.BuildKit(ReproKit, TempBlob);

        TempBlob.CreateInStream(InStr);
        Importer.Open(InStr);
        Importer.Check(TempCheckLine);
        Importer.Close();

        Assert.IsFalse(Compatibility.HasBlockingLines(TempCheckLine), 'The check of the file found something that blocks the import.');
    end;

    [Test]
    [HandlerFunctions('PersonalFieldsHandler')]
    procedure CollectSetOpensThePersonalFieldsWithKeepAndReplaceDisabled()
    begin
        RulesCanBeChanged := false;
        OpenPersonalFields('Repro Kit - Collect');
    end;

    [Test]
    [HandlerFunctions('PersonalFieldsHandler')]
    procedure FullSetOpensThePersonalFieldsWithKeepAndReplaceEnabled()
    begin
        RulesCanBeChanged := true;
        OpenPersonalFields('Repro Kit');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CompanyIsNotCreatedWithoutInsertOnCompany()
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        CompanyExists: Boolean;
        KitExists: Boolean;
    begin
        Cleanup();
        ReproKit := Library.CreateKit('TEST-PERM', Library.CreateHeader('H1'), 0);
        Commit();
        LowerPermissions('Repro Kit - Collect', 'Repro Test Tables');

        asserterror ReproKitMgt.CreateCompany(ReproKit);

        Assert.ExpectedError('You do not have permission to create and delete companies.');
        // The state is read and cleaned up before it is checked, so that a failing check leaves nothing behind.
        PermissionsMock.ClearAssignments();
        CompanyExists := Company.Get('REPRO-TEST-PERM');
        KitExists := ReproKit.Get('TEST-PERM');
        Cleanup();
        Assert.IsTrue(KitExists, 'The kit is gone.');
        Assert.IsFalse(CompanyExists, 'A company was left behind.');
        Assert.AreNotEqual(ReproKit.Status::"Company Created", ReproKit.Status, 'The kit says that it has a company.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure FullSetWithABasicSetAndTheCompanyPermissionsCreatesAndDeletesACompany()
    begin
        CreateAndDeleteCompany('TEST-PERM-FULL', 'D365 BASIC', 'Repro Test Company');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure FullSetWithAStandardSetForBusinessUsersCreatesAndDeletesACompany()
    begin
        CreateAndDeleteCompany('TEST-PERM-STD', 'D365 BUS FULL ACCESS', '');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure CollectSetWithInsertOnCompanyLeavesNoCompanyWithoutMarker()
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        CompanyExists: Boolean;
        HasMarker: Boolean;
    begin
        ReproKit := CreateOrderKit('TEST-PERM-MARK');
        LowerPermissionsForCompany('Repro Kit - Collect', 'D365 BASIC', 'Repro Test Company', true);

        asserterror ReproKitMgt.CreateCompany(ReproKit);

        Assert.ExpectedError('Creating and deleting a repro company needs the permission set Repro Kit.');
        PermissionsMock.ClearAssignments();
        CompanyExists := Company.Get('REPRO-TEST-PERM-MARK');
        if CompanyExists then
            HasMarker := CompanyHasMarker('REPRO-TEST-PERM-MARK');
        Cleanup();
        Assert.IsFalse(CompanyExists and not HasMarker, 'A company without the marker of its kit was left behind. The app cannot delete it.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure RecordsOfATableWithoutInsertPermissionAreCountedAsFailed()
    var
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
    begin
        ReproKit := CreateOrderKit('TEST-PERM-READ');
        LowerPermissionsForCompany('Repro Kit', 'D365 BASIC', 'Repro Test Company', false);

        ReproKitMgt.CreateCompany(ReproKit);

        PermissionsMock.ClearAssignments();
        ReproKitTable.Get('TEST-PERM-READ', Database::"Repro Test Line");
        Cleanup();
        Assert.AreEqual(ReproKit.Status::"Company Created", ReproKit.Status, 'The company was not created.');
        Assert.AreEqual(0, ReproKitTable."No. of Copied Records", 'A line was copied without insert permission.');
        Assert.AreEqual(1, ReproKitTable."No. of Failed Records", 'The line that could not be written is not counted as failed.');
    end;

    [Test]
    procedure CollectSetTakesAPackWithReadableTables()
    var
        TestEntry: Record "Repro Test Entry";
        TestEntryDetail: Record "Repro Test Entry Detail";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        TestEntry := CollectInventoryPack('Repro Test Tables', TempReproKitRecord);

        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestEntry), 'The entry of the pack is not in the kit.');
        Assert.IsTrue(TestEntryDetail.Get(1), 'The detail of the test is missing.');
        Assert.IsTrue(Library.InKit(TempReproKitRecord, TestEntryDetail), 'The detail of the pack is not in the kit.');
    end;

    [Test]
    procedure PackWithATableThatCannotBeReadIsLeftOut()
    var
        TestEntry: Record "Repro Test Entry";
        ReproKitTable: Record "Repro Kit Table";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
    begin
        TestEntry := CollectInventoryPack('Repro Test No Detail', TempReproKitRecord);

        Assert.IsFalse(Library.InKit(TempReproKitRecord, TestEntry), 'An entry of a pack that is left out is in the kit.');
        Assert.IsTrue(ReproKitTable.Get('T1', Database::"Repro Test Entry Detail"), 'The table that cannot be read is not in the table list.');
        Assert.AreEqual(ReproKitTable.Reason::Skipped, ReproKitTable.Reason, 'The table that cannot be read is not skipped.');
        Assert.IsTrue(ReproKitTable.Get('T1', Database::"Repro Test Entry"), 'The readable table of the pack is not in the table list.');
        Assert.AreEqual('The pack Inventory is left out because one of its tables cannot be read.', ReproKitTable."Skip Reason", 'The readable table of the pack does not say why it has no entries.');
    end;

    [PageHandler]
    procedure PersonalFieldsHandler(var PersonalFields: TestPage "Repro Kit Personal Fields")
    begin
        PersonalFields.Filter.SetFilter("Field Name", 'Name');
        Assert.IsTrue(PersonalFields.First(), 'The name is not listed as a personal field.');
        Assert.AreEqual(RulesCanBeChanged, PersonalFields.KeepField.Enabled(), 'Wrong state of the action Keep.');
        Assert.AreEqual(RulesCanBeChanged, PersonalFields.ReplaceField.Enabled(), 'Wrong state of the action Replace.');
        PersonalFields.Close();
    end;

    local procedure OpenPersonalFields(AppSet: Code[20])
    var
        TestPerson: Record "Repro Test Person";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        ReproKitCard: TestPage "Repro Kit Card";
    begin
        Library.ClearData();
        TestPerson := CreatePerson();
        LowerPermissions(AppSet, 'Repro Test Tables');
        ReproKit := Library.CreateKit('T1', TestPerson, 0);
        Library.CollectKit(ReproKit, TempReproKitRecord);

        ReproKitCard.OpenEdit();
        ReproKitCard.GoToRecord(ReproKit);
        ReproKitCard.PersonalFields.Invoke();
        ReproKitCard.Close();
    end;

    // The inventory pack of the tests consists of the test entries and their details.
    local procedure CollectInventoryPack(TestTableSet: Code[20]; var TempReproKitRecord: Record "Repro Kit Record" temporary) TestEntry: Record "Repro Test Entry"
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        ReproKit: Record "Repro Kit";
        TestPackTables: Codeunit "Repro Test Pack Tables";
    begin
        Library.ClearData();
        BindSubscription(TestPackTables);
        TestHeader := Library.CreateHeader('H1');
        Library.CreateItem('I1', '');
        Library.CreateLine('H1', 10000, TestLine.Type::Item, 'I1');
        TestEntry := Library.CreateEntry(1, 'I1', true);
        Library.CreateEntryDetail(1, 1);
        LowerPermissions('Repro Kit - Collect', TestTableSet);
        ReproKit := Library.CreateKit('T1', TestHeader, 0);
        ReproKit."Include Inventory" := true;
        ReproKit.Modify(false);
        Library.CollectKit(ReproKit, TempReproKitRecord);
    end;

    // The user has the permission set of the app, execute on all objects, and may read the companies and the test tables.
    local procedure LowerPermissions(AppSet: Code[20]; TestTableSet: Code[20])
    var
        TestHeader: Record "Repro Test Header";
    begin
        PermissionsMock.SetExactPermissionSet(AppSet);
        PermissionsMock.Assign('Repro Test Objects');
        PermissionsMock.Assign(TestTableSet);
        // Without a started mock the calls above do nothing and the test would pass with all permissions.
        Assert.IsFalse(TestHeader.WritePermission(), 'The permissions were not lowered.');
    end;

    // StandardSet is a set of Microsoft, CompanySet adds the company permissions when the standard set does not include them.
    local procedure LowerPermissionsForCompany(AppSet: Code[20]; StandardSet: Code[20]; CompanySet: Code[20]; MayWriteTestTables: Boolean)
    begin
        LowerPermissions(AppSet, 'Repro Test Tables');
        PermissionsMock.Assign(StandardSet);
        if CompanySet <> '' then
            PermissionsMock.Assign(CompanySet);
        if MayWriteTestTables then
            PermissionsMock.Assign('Repro Test Write');
    end;

    local procedure CreateAndDeleteCompany(KitCode: Code[20]; StandardSet: Code[20]; CompanySet: Code[20])
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitTable: Record "Repro Kit Table";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        NewCompanyName: Text[30];
        HasMarker: Boolean;
        StillExists: Boolean;
    begin
        ReproKit := CreateOrderKit(KitCode);
        LowerPermissionsForCompany('Repro Kit', StandardSet, CompanySet, true);

        ReproKitMgt.CreateCompany(ReproKit);
        NewCompanyName := ReproKit."Company Name";
        HasMarker := CompanyHasMarker(NewCompanyName);
        ReproKitTable.Get(KitCode, Database::"Repro Test Line");
        ReproKitMgt.DeleteCompany(ReproKit);

        PermissionsMock.ClearAssignments();
        StillExists := Company.Get(NewCompanyName);
        Cleanup();
        Assert.IsTrue(HasMarker, 'The new company does not carry the marker of its kit.');
        Assert.AreEqual(1, ReproKitTable."No. of Copied Records", 'The line was not copied.');
        Assert.AreEqual(0, ReproKitTable."No. of Failed Records", 'A line could not be written.');
        Assert.IsFalse(StillExists, 'The company was not deleted.');
        Assert.AreEqual(ReproKit.Status::"Company Deleted", ReproKit.Status, 'Wrong status after deleting.');
    end;

    local procedure CreateOrderKit(KitCode: Code[20]) ReproKit: Record "Repro Kit"
    var
        TestLine: Record "Repro Test Line";
    begin
        Cleanup();
        Library.CreateItem('I1', '');
        Library.CreateLine('H1', 10000, TestLine.Type::Item, 'I1');
        ReproKit := Library.CreateKit(KitCode, Library.CreateHeader('H1'), 0);
        Commit();
    end;

    local procedure CompanyHasMarker(CompanyNameToCheck: Text[30]): Boolean
    var
        ReproCompanyMarker: Record "Repro Company Marker";
    begin
        ReproCompanyMarker.ChangeCompany(CompanyNameToCheck);
        exit(not ReproCompanyMarker.IsEmpty());
    end;

    local procedure CreatePerson() TestPerson: Record "Repro Test Person"
    begin
        TestPerson.Init();
        TestPerson."No." := 'P1';
        TestPerson.Name := 'Real Name';
        TestPerson.Insert(false);
    end;

    local procedure Cleanup()
    begin
        Library.RemoveTestKit('TEST-PERM');
        Library.RemoveTestKit('TEST-PERM-FULL');
        Library.RemoveTestKit('TEST-PERM-STD');
        Library.RemoveTestKit('TEST-PERM-MARK');
        Library.RemoveTestKit('TEST-PERM-READ');
        Library.ClearData();
        Commit();
    end;
}
