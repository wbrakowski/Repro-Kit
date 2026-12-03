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

    [ModalPageHandler]
    procedure ChooseSecondHeader(var HeaderList: TestPage "Repro Test Header List")
    begin
        HeaderList.GoToKey('H2');
        HeaderList.OK().Invoke();
    end;
}
