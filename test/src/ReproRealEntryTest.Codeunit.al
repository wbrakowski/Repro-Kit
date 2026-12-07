namespace ReproKit.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Purchases.Payables;
using Microsoft.Sales.Receivables;
using ReproKit;
using System.Environment;
using System.TestLibraries.Utilities;

// Reads real ledger entries of the company it runs in and writes them only into a company of its own.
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
        VerifyInventoryOfItem(Item."No.", ReproKit."Company Name");
        VerifyOpenEntriesOfVendor(Item."Vendor No.", ReproKit."Company Name");
        VerifyLastGLEntry(ReproKit."Company Name");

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
                if not HasItemLedgerEntries(Item."No.") then
                    continue;
                if HasOpenVendorEntries(Item."Vendor No.") then
                    exit(true);
                if FirstItemNo = '' then
                    FirstItemNo := Item."No.";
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
        ReproKitTable.SetLoadFields("No. of Records", "No. of Failed Records");
        if ReproKitTable.Get(ReproKit.Code, TableID) then begin
            RecordsInKit := ReproKitTable."No. of Records";
            Assert.AreEqual(0, ReproKitTable."No. of Failed Records", StrSubstNo('Records of table %1 could not be written.', TableID));
        end;
        TargetRef.Open(TableID, false, ReproKit."Company Name");
        Assert.AreEqual(RecordsInKit, TargetRef.Count(), StrSubstNo('Wrong number of records of table %1 in the new company.', TableID));
    end;

    // Compared with the source company, so a kit that took too little is noticed.
    local procedure VerifyInventoryOfItem(ItemNo: Code[20]; TargetCompanyName: Text[30])
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        TargetItemLedgerEntry: Record "Item Ledger Entry";
        ValueEntry: Record "Value Entry";
        TargetValueEntry: Record "Value Entry";
        ItemApplicationEntry: Record "Item Application Entry";
        TargetItemApplicationEntry: Record "Item Application Entry";
    begin
        ItemLedgerEntry.SetRange("Item No.", ItemNo);
        TargetItemLedgerEntry.ChangeCompany(TargetCompanyName);
        TargetItemLedgerEntry.SetRange("Item No.", ItemNo);
        Assert.AreEqual(ItemLedgerEntry.Count(), TargetItemLedgerEntry.Count(), 'The item does not have all its item ledger entries in the new company.');
        ValueEntry.SetRange("Item No.", ItemNo);
        TargetValueEntry.ChangeCompany(TargetCompanyName);
        TargetValueEntry.SetRange("Item No.", ItemNo);
        Assert.AreEqual(ValueEntry.Count(), TargetValueEntry.Count(), 'The item does not have all its value entries in the new company.');
        ItemLedgerEntry.SetLoadFields("Entry No.");
        ItemLedgerEntry.FindFirst();
        ItemApplicationEntry.SetRange("Item Ledger Entry No.", ItemLedgerEntry."Entry No.");
        TargetItemApplicationEntry.ChangeCompany(TargetCompanyName);
        TargetItemApplicationEntry.SetRange("Item Ledger Entry No.", ItemLedgerEntry."Entry No.");
        Assert.AreEqual(ItemApplicationEntry.Count(), TargetItemApplicationEntry.Count(), 'The first item ledger entry of the item does not have all its application entries in the new company.');
    end;

    local procedure VerifyOpenEntriesOfVendor(VendorNo: Code[20]; TargetCompanyName: Text[30])
    var
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        TargetVendorLedgerEntry: Record "Vendor Ledger Entry";
        TargetDetailedVendorLedgEntry: Record "Detailed Vendor Ledg. Entry";
    begin
        if not HasOpenVendorEntries(VendorNo) then
            exit;
        VendorLedgerEntry.SetRange("Vendor No.", VendorNo);
        VendorLedgerEntry.SetRange(Open, true);
        TargetVendorLedgerEntry.ChangeCompany(TargetCompanyName);
        TargetVendorLedgerEntry.SetRange("Vendor No.", VendorNo);
        Assert.AreEqual(VendorLedgerEntry.Count(), TargetVendorLedgerEntry.Count(), 'The vendor of the item does not have exactly its open entries in the new company.');
        TargetDetailedVendorLedgEntry.ChangeCompany(TargetCompanyName);
        TargetDetailedVendorLedgEntry.SetRange("Vendor No.", VendorNo);
        Assert.IsFalse(TargetDetailedVendorLedgEntry.IsEmpty(), 'The open entries of the vendor have no detailed entries in the new company.');
    end;

    // The last G/L entry comes with the open entries, whichever customer or vendor they belong to.
    local procedure VerifyLastGLEntry(TargetCompanyName: Text[30])
    var
        GLEntry: Record "G/L Entry";
        TargetGLEntry: Record "G/L Entry";
        TargetCustLedgerEntry: Record "Cust. Ledger Entry";
        TargetVendorLedgerEntry: Record "Vendor Ledger Entry";
    begin
        TargetCustLedgerEntry.ChangeCompany(TargetCompanyName);
        TargetVendorLedgerEntry.ChangeCompany(TargetCompanyName);
        if TargetCustLedgerEntry.IsEmpty() and TargetVendorLedgerEntry.IsEmpty() then
            exit;
        GLEntry.SetLoadFields("Entry No.");
        Assert.IsTrue(GLEntry.FindLast(), 'The source company has no G/L entry.');
        TargetGLEntry.ChangeCompany(TargetCompanyName);
        Assert.IsTrue(TargetGLEntry.Get(GLEntry."Entry No."), 'The last G/L entry is missing in the new company.');
    end;

    local procedure Cleanup()
    begin
        Library.RemoveTestKit('TEST-REAL');
        Commit();
    end;
}
