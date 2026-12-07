namespace ReproKit.Test;

using ReproKit;
using System.TestLibraries.Utilities;

codeunit 98613 "Repro Kit Card Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";

    [Test]
    [HandlerFunctions('ChooseSecondHeader')]
    procedure ChooseRecordSetsTheRootFilter()
    var
        FirstHeader: Record "Repro Test Header";
        SecondHeader: Record "Repro Test Header";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        ReproKitCard: TestPage "Repro Kit Card";
    begin
        Library.ClearData();
        FirstHeader := Library.CreateHeader('H1');
        SecondHeader := Library.CreateHeader('H2');
        ReproKit.Init();
        ReproKit.Code := 'T1';
        ReproKit."Root Table ID" := Database::"Repro Test Header";
        ReproKit.Insert(true);

        ReproKitCard.OpenEdit();
        ReproKitCard.GoToRecord(ReproKit);
        ReproKitCard.ChooseRecord.Invoke();
        ReproKitCard.Close();

        ReproKit.Get('T1');
        Library.CollectKit(ReproKit, TempReproKitRecord);
        Assert.IsTrue(Library.InKit(TempReproKitRecord, SecondHeader), 'The chosen record is missing.');
        Assert.IsFalse(Library.InKit(TempReproKitRecord, FirstHeader), 'Another record was taken.');
    end;

    [Test]
    procedure ListDoesNotShowAnonymizeOnExportForAnImportedKit()
    var
        LocalKit: Record "Repro Kit";
        ImportedKit: Record "Repro Kit";
        ReproKits: TestPage "Repro Kits";
    begin
        // An imported kit cannot be exported, so a Yes in this column would promise something that never happens.
        Library.ClearData();
        LocalKit := Library.CreateKit('T1', Library.CreateHeader('H1'), 0);
        ImportedKit := Library.CreateKit('T2', Library.CreateHeader('H2'), 0);
        ImportedKit.Origin := ImportedKit.Origin::Imported;
        ImportedKit.Modify(false);

        ReproKits.OpenView();
        ReproKits.GoToRecord(LocalKit);
        Assert.IsTrue(ReproKits."Anonymize on Export".AsBoolean(), 'A kit of this environment does not show the anonymization.');
        ReproKits.GoToRecord(ImportedKit);
        Assert.IsFalse(ReproKits."Anonymize on Export".AsBoolean(), 'An imported kit shows Anonymize on Export.');
        ReproKits.Close();
    end;

    [Test]
    [HandlerFunctions('ListShowsOnlySecondHeader')]
    procedure ChooseRecordStartsFromTheRootFilter()
    var
        FirstHeader: Record "Repro Test Header";
        SecondHeader: Record "Repro Test Header";
        ReproKit: Record "Repro Kit";
        ReproKitCard: TestPage "Repro Kit Card";
    begin
        Library.ClearData();
        FirstHeader := Library.CreateHeader('H1');
        SecondHeader := Library.CreateHeader('H2');
        ReproKit := Library.CreateKit('T1', SecondHeader, 0);

        ReproKitCard.OpenEdit();
        ReproKitCard.GoToRecord(ReproKit);
        ReproKitCard.ChooseRecord.Invoke();
        ReproKitCard.Close();
    end;

    [Test]
    [HandlerFunctions('PersonalFieldsShowTheName')]
    procedure CardSetsThePacksAndOpensThePersonalFields()
    var
        TestPerson: Record "Repro Test Person";
        ReproKit: Record "Repro Kit";
        TempReproKitRecord: Record "Repro Kit Record" temporary;
        ReproKitCard: TestPage "Repro Kit Card";
    begin
        Library.ClearData();
        TestPerson.Init();
        TestPerson."No." := 'P1';
        TestPerson.Name := 'Real Name';
        TestPerson.Insert(false);
        ReproKit := Library.CreateKit('T1', TestPerson, 0);
        Library.CollectKit(ReproKit, TempReproKitRecord);

        ReproKitCard.OpenEdit();
        ReproKitCard.GoToRecord(ReproKit);
        Assert.IsTrue(ReproKitCard."Anonymize on Export".AsBoolean(), 'The card does not show the anonymization as switched on.');
        Assert.IsFalse(ReproKitCard.Anonymized.Visible(), 'The card of a local kit shows whether a file was anonymized.');
        ReproKitCard."Include Inventory".SetValue(true);
        ReproKitCard."Include Open Entries".SetValue(true);
        ReproKitCard.PersonalFields.Invoke();
        ReproKitCard.Close();

        ReproKit.Get('T1');
        Assert.IsTrue(ReproKit."Include Inventory", 'The inventory pack was not stored.');
        Assert.IsTrue(ReproKit."Include Open Entries", 'The open entries pack was not stored.');
    end;

    [Test]
    procedure ImportedKitCannotChangePacksOrAnonymization()
    var
        TestHeader: Record "Repro Test Header";
        ReproKit: Record "Repro Kit";
        ReproKitCard: TestPage "Repro Kit Card";
    begin
        Library.ClearData();
        TestHeader := Library.CreateHeader('H1');
        ReproKit := Library.CreateKit('T1', TestHeader, 0);
        ReproKit.Origin := ReproKit.Origin::Imported;
        ReproKit.Modify(false);

        ReproKitCard.OpenEdit();
        ReproKitCard.GoToRecord(ReproKit);

        Assert.IsFalse(ReproKitCard."Include Inventory".Editable(), 'The inventory pack can be changed for an imported kit.');
        Assert.IsFalse(ReproKitCard."Include Open Entries".Editable(), 'The open entries pack can be changed for an imported kit.');
        Assert.IsFalse(ReproKitCard."Anonymize on Export".Visible(), 'The card of an imported kit offers to anonymize on export.');
        Assert.IsTrue(ReproKitCard.Anonymized.Visible(), 'The card of an imported kit does not show whether the file was anonymized.');
        ReproKitCard.Close();
    end;

    [PageHandler]
    procedure PersonalFieldsShowTheName(var PersonalFields: TestPage "Repro Kit Personal Fields")
    begin
        PersonalFields.Filter.SetFilter("Field Name", 'Name');
        Assert.IsTrue(PersonalFields.First(), 'The name is not listed as a personal field.');
        Assert.AreEqual(Format("Repro Kit Field Action"::Replace), PersonalFields.Action.Value(), 'The name is not replaced.');
        PersonalFields.Filter.SetFilter("Field Name", '');
        PersonalFields.ShowAllFields.Invoke();
        PersonalFields.Filter.SetFilter("Field Name", 'Header Code');
        Assert.IsFalse(PersonalFields.First(), 'A field that points to another record is offered.');
        PersonalFields.Close();
    end;

    [ModalPageHandler]
    procedure ListShowsOnlySecondHeader(var HeaderList: TestPage "Repro Test Header List")
    begin
        HeaderList.First();
        Assert.AreEqual('H2', HeaderList.Code.Value(), 'The list ignores the root filter.');
        Assert.IsFalse(HeaderList.Next(), 'The list shows more than the filtered record.');
        HeaderList.Cancel().Invoke();
    end;

    [ModalPageHandler]
    procedure ChooseSecondHeader(var HeaderList: TestPage "Repro Test Header List")
    begin
        HeaderList.GoToKey('H2');
        HeaderList.OK().Invoke();
    end;
}
