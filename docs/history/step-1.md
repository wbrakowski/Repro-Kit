# Step 1: Core in One Environment

> Historical work order, kept as a record of how the app was built. It is not updated. The current state is in [README.md](../../README.md) and [concept.md](../concept.md).

Read `concept.md` and `.github/copilot-instructions.md` first. This step delivers the smallest useful version: pick a record, see what would be copied, copy it into a new company in the same database, delete that company again. No file export, no rules, no neutralizing yet.

## Objects (app, ids from 98500)

Tables
- `Repro Kit` (`DataPerCompany = false`): the register. Code (primary key, Code[20]), Description, Source Company Name, Root Table ID, Root Table Caption (FlowField or filled on validate), Root Filter (view text, Text[2048]), Status (enum: New, Collected, Company Created, Company Deleted), Company Name (Text[30]), Company Id (Guid), Kit Id (Guid, set on insert), No. of Tables, No. of Records, Keep (Boolean), Delete After (Date), Created At, Created By.
- `Repro Kit Table` (`DataPerCompany = false`): Kit Code, Table ID (primary key together), Table Caption, Reason (enum: Root, Reference, Detail, Small Table, Dimension Set, Skipped), No. of Records, Truncated, No. of Copied Records, No. of Failed Records, Skip Reason (Text[250]).
- `Repro Kit Record` (`TableType = Temporary`): Table ID, Record System Id (primary key together), Reason, Processed. The work list of the collector; never stored.
- `Repro Company Marker` (company-specific): Primary Key, Kit Id. One record inside every repro company.

Enums: `Repro Kit Status`, `Repro Kit Reason`.

Codeunits
- `Repro Kit Collector`: census, size rule, dimension sets, relation rule. Fills `Repro Kit Record` (temporary) and `Repro Kit Table`. Read-only on business data.
- `Repro Kit Relation Reader`: wraps `Table Relations Metadata` (relations of a field, conditions hold for a record, tables pointing to a table through a primary key field, same-name primary key narrowing). Caches per table.
- `Repro Kit Copier`: copies the collected records into the target company. One `RecordRef` pair per table, `Insert(false, true)`.
- `Repro Company Mgt.`: create company with register entry and marker, delete company with all checks, production check, name building (`REPRO-` plus kit code, 30 characters at most).
- `Repro Kit Mgt.`: the entry points used by the pages (`Collect`, `CreateCompany`, `DeleteCompany`, `DeleteExpired`). No dialogs.

Pages
- `Repro Kits` (list, `UsageCategory = Lists`, `ApplicationArea = All`): fields of the register; actions New Kit (opens the card), Collect and Preview, Create Company, Open Company (hyperlink with the company in the URL), Delete Company, Delete Expired Companies.
- `Repro Kit Card`: Code, Description, Root Table ID (lookup on `AllObjWithCaption`, tables only), Root Filter with assist edit (`FilterPageBuilder` on the chosen table), limits (Small Table Limit, default 2,000), part with the tables.
- `Repro Kit Tables` (list part and list): preview and result.

Permission sets: `Repro Kit` (all functions of the app), `Repro Kit - Collect` (read-only use: register and preview, not enough to create a company). Both assignable. Found in version 0.2.2.0: creating and deleting a company also need insert and delete permission on `Company`, which neither set grants.

## Behavior

Collect (`Repro Kit Collector`)
1. Error when the root filter is empty or matches more than 50 records.
2. Census of all company tables with `RecordRef.Count()` and `ReadUncommitted`; tables the user cannot read (`ReadPermission()` false) become `Skipped` lines. Progress dialog only when `GuiAllowed()`.
3. Size rule, dimension sets and relation rule exactly as in `concept.md`, section "Collecting", including the limits and the truncated flag.
4. Result: `Repro Kit Table` lines and status `Collected`. Collect can be repeated; it replaces the earlier lines.

Create company (`Repro Company Mgt.`, `Repro Kit Copier`)
1. Refuse in a Business Central online production environment. Refuse when the company name already exists or the kit already has a company.
2. Insert the company, commit, write Company Name and Company Id into the register, insert the marker record in the new company.
3. Collect again in the same call (the temporary work list is not stored), then copy table by table, commit per table. Count copied and failed records per table.
4. Skip BLOB, Media and MediaSet fields. Skip fields with numbers from 2000000000 except `SystemId`, which is set explicitly.
5. Status `Company Created`.

Delete company (`Repro Company Mgt.`)
- All checks from `concept.md`, section "Deleting". Each failed check has its own error text. The page asks twice. After deletion: status `Company Deleted`, Company Name stays for the log, Company Id is cleared.

## Tests (test app, ids from 98600)

Test tables: `Repro Test Header` (Code), `Repro Test Line` (Header Code, Line No.; relation to the header; fields of type DateFormula, Duration, Decimal, Date, Guid, Option; a Type field and a "No." field with a conditional relation to `Repro Test Header` or `Repro Test Item`), `Repro Test Item` (No.), `Repro Test Link` (Header Code, Item No., both in the primary key and both with relations), `Repro Test Entry` (Entry No. Integer; relation to the header), `Repro Test Setup` (Primary Key).

Collector
- A reference is followed; a blank reference is ignored.
- A conditional relation follows the branch that matches the record.
- Detail records through a primary key field are taken; the entry table is not.
- A link record is only taken when the other parent is in the kit.
- A cycle (two records referring to each other) ends.
- The limit per relation step sets the truncated flag and stops at the limit.
- Small table: taken completely at the limit, not above it; an entry table is never taken by the size rule.
- Same-name primary key narrowing: lines of another header with the same line key are not taken.

Company and copy
- Name building: prefix, upper case, cut to 30 characters.
- Each delete check fails with its own error: wrong prefix, no register entry, different company id, missing marker, current company.
- One integration test with `[TransactionModel(TransactionModel::AutoCommit)]`: create kit, collect, create company `REPRO-TEST...`, verify record count, a DateFormula value and `SystemId` in the new company, delete the company, verify it is gone. Removes a leftover `REPRO-TEST...` company at the start.

Not covered in step 1: pages, the production check (not reachable in a sandbox), real business tables.

## Manual Check at the End

In the demo company: create a kit for one sales order, look at the preview (sales header and lines, customer, items with units of measure, payment terms, posting setups, number series, dimension tables), create the company, sign in to it in the web client, open the sales order, release it. Note everything that fails or differs and add it to `concept.md` ("Still open" and "Known Limits").

## Not in This Step

File export and import, manifest check, BLOB, findings, neutralizing, rules, anonymization, agent interface. Do not add them early.
