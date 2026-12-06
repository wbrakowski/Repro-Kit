namespace ReproKit.Test;

using ReproKit;
using System.TestLibraries.Utilities;

codeunit 98618 "Repro Log Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure SuppressedLogWritesNothing()
    var
        ReproKitLog: Record "Repro Kit Log";
        LogMgt: Codeunit "Repro Kit Log Mgt.";
    begin
        ReproKitLog.DeleteAll();
        LogMgt.Suppress(true);

        LogMgt.Log(18, 'Suppressed');

        LogMgt.Suppress(false);
        Assert.IsTrue(ReproKitLog.IsEmpty(), 'A suppressed log wrote an entry.');
    end;

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure LogWritesEntryAndStartRunClearsIt()
    var
        ReproKitLog: Record "Repro Kit Log";
        LogMgt: Codeunit "Repro Kit Log Mgt.";
    begin
        ReproKitLog.DeleteAll();
        LogMgt.Suppress(false);
        LogMgt.Enable();

        LogMgt.Log(18, 'First step');

        Assert.AreEqual(1, ReproKitLog.Count(), 'The step is not logged.');
        ReproKitLog.FindFirst();
        Assert.AreEqual(18, ReproKitLog."Table ID", 'Wrong table in the log.');
        Assert.AreEqual('First step', ReproKitLog.Message, 'Wrong message in the log.');

        LogMgt.StartRun();

        Assert.IsTrue(ReproKitLog.IsEmpty(), 'The entries of the previous run are still there.');
    end;
}
