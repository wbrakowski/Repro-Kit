namespace ReproKit.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Purchases.Payables;
using ReproKit;
using System.Environment;
using System.TestLibraries.Utilities;

// The other tests put tables of their own in the place of the ledger tables. This one reads the ledger entries
// of an item of the demo company and writes them into a company of its own. It changes nothing in the demo company.
codeunit 98619 "Repro Real Entry Test"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Repro Test Library";

    [Test]
    [TransactionModel(TransactionModel::AutoCommit)]
    procedure RealEntriesArriveInTheNewCompany()
    var
        Item: Record Item;
        Company: Record Company;
        ReproKit: Record "Repro Kit";
        ReproKitMgt: Codeunit "Repro Kit Mgt.";
    begin
        Cleanup();
        // Without demo data the test does nothing: it must not create items or post in the company it runs in.
        if not FindItemWithEntries(Item) then
            exit;
        ReproKit := CreateKit(Item);

        ReproKitMgt.CreateCompany(ReproKit);

        VerifyPackTables(ReproKit);
        VerifyEntriesOfItem(Item, ReproKit."Company Name");
        ReproKitMgt.DeleteCompany(ReproKit);
        Assert.IsFalse(Company.Get('REPRO-TEST-REAL'), 'The company still exists.');
        Cleanup();
    end;

    // An item whose vendor has open entries is preferred, so that both packs have something to write.
    local procedure FindItemWithEntries(var Item: Record Item): Boolean
    var
        FirstItemNo: Code[20];
    begin
        Item.SetLoadFields("No.", "Vendor No.");
        if Item.FindSet() then
            repeat
                if HasItemLedgerEntries(Item."No.") then begin
                    if HasOpenVendorEntries(Item."Vendor No.") then
                        exit(true);
                    if FirstItemNo = '' then
                        FirstItemNo := Item."No.";
                end;
            until Item.Next() = 0;
        if FirstItemNo = '' then
            exit(false);
        exit(Item.Get(FirstItemNo));
    end;

    local procedure HasItemLedgerEntries(ItemNo: Code[20]): Boolean
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
    begin
        ItemLedgerEntry.SetRange("Item No.", ItemNo);
        exit(not ItemLedgerEntry.IsEmpty());
    end;

    local procedure HasOpenVendorEntries(VendorNo: Code[20]): Boolean
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
    begin
        if VendorNo = '' then
            exit(false);
        VendorLedgerEntry.SetRange("Vendor No.", VendorNo);
        VendorLedgerEntry.SetRange(Open, true);
        exit(not VendorLedgerEntry.IsEmpty());
    end;

    local procedure CreateKit(Item: Record Item) ReproKit: Record "Repro Kit"
    begin
        ReproKit := Library.CreateKit('TEST-REAL', Item, 0);
        ReproKit."Include Inventory" := true;
        ReproKit."Include Open Entries" := true;
        ReproKit.Modify(false);
        Commit();
    end;

    local procedure VerifyPackTables(ReproKit: Record "Repro Kit")
    var
        TempPackTable: Record "Repro Kit Pack Table" temporary;
        EntryPacks: Codeunit "Repro Kit Entry Packs";
    begin
        EntryPacks.GetStandardPackTables(TempPackTable);
        TempPackTable.FindSet();
        repeat
            VerifyTable(ReproKit, TempPackTable."Table ID");
        until TempPackTable.Next() = 0;
    end;

    local procedure VerifyTable(ReproKit: Record "Repro Kit"; TableID: Integer)
    var
        ReproKitTable: Record "Repro Kit Table";
        TargetRef: RecordRef;
        RecordsInKit: Integer;
    begin
        if ReproKitTable.Get(ReproKit.Code, TableID) then begin
            RecordsInKit := ReproKitTable."No. of Records";
            Assert.AreEqual(0, ReproKitTable."No. of Failed Records", StrSubstNo('Records of table %1 could not be written.', TableID));
        end;
        TargetRef.Open(TableID, false, ReproKit."Company Name");
        Assert.AreEqual(RecordsInKit, TargetRef.Count(), StrSubstNo('Wrong number of records of table %1 in the new company.', TableID));
    end;

    // The numbers above come from the kit. These come from the demo company, so a kit that took too little is noticed.
    local procedure VerifyEntriesOfItem(Item: Record Item; TargetCompanyName: Text[30])
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        TargetItemLedgerEntry: Record "Item Ledger Entry";
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        TargetVendorLedgerEntry: Record "Vendor Ledger Entry";
        GLEntry: Record "G/L Entry";
        TargetGLEntry: Record "G/L Entry";
    begin
        ItemLedgerEntry.SetRange("Item No.", Item."No.");
        TargetItemLedgerEntry.ChangeCompany(TargetCompanyName);
        TargetItemLedgerEntry.SetRange("Item No.", Item."No.");
        Assert.AreEqual(ItemLedgerEntry.Count(), TargetItemLedgerEntry.Count(), 'The item does not have all its item ledger entries in the new company.');
        if not HasOpenVendorEntries(Item."Vendor No.") then
            exit;
        VendorLedgerEntry.SetRange("Vendor No.", Item."Vendor No.");
        VendorLedgerEntry.SetRange(Open, true);
        TargetVendorLedgerEntry.ChangeCompany(TargetCompanyName);
        TargetVendorLedgerEntry.SetRange("Vendor No.", Item."Vendor No.");
        Assert.AreEqual(VendorLedgerEntry.Count(), TargetVendorLedgerEntry.Count(), 'The vendor of the item does not have exactly its open entries in the new company.');
        GLEntry.SetLoadFields("Entry No.");
        GLEntry.FindLast();
        TargetGLEntry.ChangeCompany(TargetCompanyName);
        Assert.IsTrue(TargetGLEntry.Get(GLEntry."Entry No."), 'The last G/L entry is missing in the new company.');
    end;

    local procedure Cleanup()
    begin
        Library.RemoveTestKit('TEST-REAL');
        Commit();
    end;
}
