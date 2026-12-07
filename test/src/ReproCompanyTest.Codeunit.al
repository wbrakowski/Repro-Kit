namespace ReproKit.Test;

using ReproKit;
using System.Environment;
using System.TestLibraries.Utilities;

codeunit 98612 "Repro Company Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";
        ReproCompanyMgt: Codeunit "Repro Company Mgt.";

    [Test]
    procedure CompanyNameHasPrefixAndUpperCase()
    begin
        Assert.AreEqual('REPRO-ABC-1', ReproCompanyMgt.BuildCompanyName('abc-1'), 'Wrong company name.');
        Assert.IsTrue(StrLen(ReproCompanyMgt.BuildCompanyName('12345678901234567890')) <= 30, 'The name is too long.');
    end;

    [Test]
    procedure DeleteFailsForWrongPrefix()
    begin
        asserterror ReproCompanyMgt.DeleteCompany('OTHER-COMPANY');
        Assert.ExpectedError('Only companies whose name starts with REPRO- can be deleted.');
    end;

    [Test]
    procedure DeleteFailsForCurrentCompany()
    begin
        asserterror ReproCompanyMgt.DeleteCompany(CopyStr(CompanyName(), 1, 30));
        Assert.ExpectedError('You cannot delete the company you are signed in to.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure DeleteFailsWithoutRegisterEntry()
    begin
        Cleanup();
        InsertCompany('REPRO-TEST-NOREG');

        asserterror ReproCompanyMgt.DeleteCompany('REPRO-TEST-NOREG');

        Assert.ExpectedError('The company REPRO-TEST-NOREG was not created by a kit. It is not in the register.');
        Cleanup();
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure DeleteFailsForDifferentCompanyId()
    var
        ReproKit: Record "Repro Kit";
    begin
        Cleanup();
        InsertCompany('REPRO-TEST-ID');
        InsertKit('TEST-ID', 'REPRO-TEST-ID', CreateGuid(), ReproKit);

        asserterror ReproCompanyMgt.DeleteCompany('REPRO-TEST-ID');

        Assert.ExpectedError('The company REPRO-TEST-ID is not the company the kit created. The company ids differ.');
        Cleanup();
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure DeleteFailsWithoutMarker()
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
    begin
        Cleanup();
        InsertCompany('REPRO-TEST-MARKER');
        Company.Get('REPRO-TEST-MARKER');
        InsertKit('TEST-MARKER', 'REPRO-TEST-MARKER', Company.SystemId, ReproKit);

        asserterror ReproCompanyMgt.DeleteCompany('REPRO-TEST-MARKER');

        Assert.ExpectedError('The company REPRO-TEST-MARKER does not carry the marker of its kit.');
        Cleanup();
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure NoCompanyIsLeftBehindWhenTheMarkerCannotBeWritten()
    var
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        TestMarkerBlock: Codeunit "Repro Test Marker Block";
        CompanyExists: Boolean;
    begin
        Cleanup();
        ReproKit := Library.CreateKit('TEST-NOMARK', Library.CreateHeader('H1'), 0);
        Commit();
        BindSubscription(TestMarkerBlock);

        asserterror ReproCompanyMgt.CreateCompany(ReproKit);

        Assert.ExpectedError('The test refuses the marker.');
        UnbindSubscription(TestMarkerBlock);
        CompanyExists := Company.Get('REPRO-TEST-NOMARK');
        ReproKit.Get('TEST-NOMARK');
        Cleanup();
        Assert.IsFalse(CompanyExists, 'A company without a marker was left behind.');
        Assert.IsTrue(IsNullGuid(ReproKit."Company Id"), 'The kit points to a company that was not created.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure KitCopiesIntoNewCompanyAndCompanyIsDeleted()
    var
        TestHeader: Record "Repro Test Header";
        TestLine: Record "Repro Test Line";
        TestItem: Record "Repro Test Item";
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
        TargetRef: RecordRef;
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
        TestLine.Modify(false);
        ExpectedPeriod := Format(TestLine.Period);
        ReproKit := Library.CreateKit('TEST-INT', TestHeader, 0);

        ReproKitMgt.CreateCompany(ReproKit);

        Assert.AreEqual(ReproKit.Status::"Company Created", ReproKit.Status, 'Wrong status.');
        Assert.AreEqual('REPRO-TEST-INT', ReproKit."Company Name", 'Wrong company name.');
        Assert.IsTrue(Company.Get('REPRO-TEST-INT'), 'The company was not created.');
        Assert.AreEqual(Company.SystemId, ReproKit."Company Id", 'Wrong company id.');
        TargetRef.Open(Database::"Repro Test Line", false, 'REPRO-TEST-INT');
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of lines in the new company.');
        Assert.IsTrue(TargetRef.GetBySystemId(TestLine.SystemId), 'The line has another system id in the new company.');
        Assert.AreEqual(ExpectedPeriod, Format(TargetRef.Field(TestLine.FieldNo(Period)).Value()), 'The date formula differs.');
        Assert.AreEqual(Format(TestLine.Length), Format(TargetRef.Field(TestLine.FieldNo(Length)).Value()), 'The duration differs.');
        Assert.AreEqual(Format(TestLine.Quantity), Format(TargetRef.Field(TestLine.FieldNo(Quantity)).Value()), 'The quantity differs.');
        TargetRef.Close();
        TargetRef.Open(Database::"Repro Test Item", false, 'REPRO-TEST-INT');
        Assert.AreEqual(1, TargetRef.Count(), 'Wrong number of items in the new company.');
        TargetRef.Close();

        ReproKitMgt.DeleteCompany(ReproKit);

        Assert.IsFalse(Company.Get('REPRO-TEST-INT'), 'The company still exists.');
        Assert.AreEqual(ReproKit.Status::"Company Deleted", ReproKit.Status, 'Wrong status after deleting.');
        Assert.IsTrue(IsNullGuid(ReproKit."Company Id"), 'The company id was not cleared.');
        Cleanup();
    end;

    local procedure InsertCompany(CompanyNameToInsert: Text[30])
    var
        Company: Record Company;
    begin
        Company.Init();
        Company.Name := CompanyNameToInsert;
        Company."Display Name" := CompanyNameToInsert;
        Company.Insert(false);
        Commit();
    end;

    local procedure InsertKit(KitCode: Code[20]; KitCompanyName: Text[30]; KitCompanyId: Guid; var ReproKit: Record "Repro Kit")
    begin
        ReproKit.Init();
        ReproKit.Code := KitCode;
        ReproKit.Insert(true);
        ReproKit."Company Name" := KitCompanyName;
        ReproKit."Company Id" := KitCompanyId;
        ReproKit.Modify(false);
        Commit();
    end;

    local procedure Cleanup()
    begin
        Library.RemoveTestKit('TEST-NOREG');
        Library.RemoveTestKit('TEST-ID');
        Library.RemoveTestKit('TEST-MARKER');
        Library.RemoveTestKit('TEST-NOMARK');
        Library.RemoveTestKit('TEST-INT');
        Library.ClearData();
        Commit();
    end;
}
