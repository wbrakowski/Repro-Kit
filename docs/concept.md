# Repro Kit: Concept

## Goal

A bug or a scenario from one environment (for example a sales order with assembled items) should be reproducible in another environment (development container, sandbox) as closely as possible. Repro Kit collects one or more records together with everything they need to behave the same way, puts that into a new company created by the app, and can delete that company again.

Main audience: normal users in the web client. An interface for scripts or AI agents is optional and comes last.

## Core Decisions

| Topic | Decision | Reason |
|---|---|---|
| Target of the data | Always a **new, empty company** with the name prefix `REPRO-`. No import into existing companies, no overwrite or merge modes. | Nothing can collide in an empty company: primary keys, `SystemId`, entry numbers, dimension set ids and number series state stay exactly as in the source. Merging into existing data is where all the hard cases are. |
| Setup and master data | **Size rule**: every company table with at most N records (default 2,000) is copied completely. | No classification of setup tables needed. Posting setups, G/L accounts, number series and app setups are included automatically, and so is data that code reads with `Get` on fixed codes, which table relations cannot find. |
| Large tables | **Relation rule**: starting from the chosen records, follow table relations (see "Collecting"). | Brings the customer, the items and their details without copying the whole table. |
| Ledgers and history | Not copied by default. This follows from the relation rule (entry tables are no detail tables) plus an exclusion in the size rule. Opt-in packs from step 3. | A partial ledger is inconsistent by nature. |
| Environment | Not copied but recorded in a manifest (BC version, country, installed apps with versions) and compared before import. Differences only warn: the import is not restricted to the same version. | Upgrade code does not run for imported data. |
| Product | Own app, own repository, target Cloud (also runs on-premises), id range 98500-98599. | Collecting must be installable where the problem occurs, including production, without bringing deletion features along. |
| Customer-specific knowledge | Rules as data (later: rule table with file import and export), never in this repository. | The repository is public. |

Rejected alternatives: the standard "Copy Company" (same database only, copies everything), configuration packages (filters per table do not fit arbitrary record sets, import runs with validation), database backup or environment copy (all personal data, exact same version and all apps required).

## Collecting

Input: a root table and a filter on it (standard filter dialog), for example one sales header.

1. **Census**: find out how many records every company table has (`TableType` Normal, `DataPerCompany`, not removed, number below 2000000000). A table is only read up to the small table limit instead of being counted completely. The census runs in short background sessions of 200 tables each. A table whose session stops is skipped and the next session continues behind it.
2. **Small tables**: every table with 1 to N records is taken completely. Exceptions:
   - entry tables (primary key is a single Integer or BigInteger field),
   - the exclusion list (job queue entries and their log, the app's own tables),
   - tables the user cannot read (listed as skipped).
   Records of small tables are not used as starting points for the relation rule.
3. **Dimension sets**: `Dimension Set Entry` and `Dimension Set Tree Node` are always taken completely, so dimension set ids stay valid and new sets get correct ids in the repro company. A warning is shown above 100,000 rows.
4. **Relation rule** for all other tables, as a work list starting with the root records, using `Table Relations Metadata`:
   - **References (up)**: for every field with a relation and a value, take the related record. Conditional relations are evaluated against the real record, nothing is inserted for that (all conditions of one relation number must hold, types CONST and FILTER).
   - **Details (down)**: take records of other tables that point to the current record **through a field that is part of their primary key** (sales lines, item units of measure, item variants, ship-to addresses, default dimensions, BOM components). A detail record is only taken when all other records its primary key points to are already in the kit or live in a small table. This keeps link tables from pulling in new master records (a vendor does not drag in all items through the item vendor table). A detail table is only read when the filter hits the first field of one of its keys. Other tables are logged as skipped instead of being scanned.
   - The rule is repeated until nothing new is found.
   - Narrowing: `Table Relations Metadata` does not contain `where(X = field(Y))` filters. When following a relation in either direction, primary key fields with the same name on both sides are filtered as well (document type of line and header).
   - Limits: 1,000 records per relation step, 100,000 records per kit. Reaching a limit never fails silently, it is shown as "truncated" in the preview.
5. **Entry packs** (optional, per kit): after the relation rule, a pack adds the ledger entries of the records the kit uses. "Include Inventory": item ledger, value, item application and warehouse entries per item. "Include Open Entries": open customer and vendor ledger entries with their detailed entries, plus the last G/L entry so that new entries get free numbers. A record is used when it was taken as root, reference or detail, or when such a record or one of its details in a small table points to it. Records that are only there through the size rule get no entries. All entries of one record or none: above 10,000 entries per record and table, or when the kit limit is reached, the record gets nothing and the table line says so. Entries are not starting points for the relation rule. Details in [history/step-3.md](history/step-3.md).
6. **Preview**: one line per table with number of records and reason (root, reference, detail, small table, dimension set, entry pack, skipped), plus truncations. Nothing is copied before the user has seen it.

Collect and Preview, Export to File and Create Company run the collection in a background session. The web client session only waits and shows the current step, so a collection that stops does not end the user session. Every step is written to a log, the last entry shows where a collection stopped. A test run cannot start sessions: the test app switches to the calling session through the event `OnBeforeCollect`.

## Copying

- Create the company (`Company.Insert`), write the register entry (table without company scope, with the company id) and the marker record inside the new company, all in one transaction: when the marker cannot be written, no company is left behind.
- For every collected record: open the same table in the new company (`RecordRef.Open(TableNo, false, CompanyName)`), copy all fields of class Normal that are not removed, set `SystemId`, `Insert(false, true)`. No triggers, no validation.
- Field types: step 1 copies everything except BLOB, Media and MediaSet (listed as "not copied"). The file format in step 2 adds BLOB as Base64 and writes DateFormula and Duration culture-invariant. Media and MediaSet stay excluded, RecordId follows later.
- Fields and tables that do not exist in the target (app missing) are skipped and listed.
- After the copy: neutralize what must not run in a copy (from step 4): disable services as the base application does after an environment copy, blank fields that look like endpoints or credentials (name contains URL, password, token, secret, key), both shown in the result.

## Deleting

Only companies created by this app. All of these must hold: name starts with `REPRO-`, register entry exists with the same company id, marker record inside the company carries the same kit id, the company is not the current one. Two confirmations in the page, as on the standard Companies page. The register has "Keep" and "Delete After"; an action deletes all expired companies that are not kept.

## Safety

- Collecting only reads and may run in production.
- Creating and deleting a repro company is refused in a Business Central online production environment. On-premises installations cannot be told apart; there the design is the safeguard: existing companies are never written to and only own companies can be deleted.
- The app does not elevate permissions.
- Creating and deleting a company needs the system permissions "Create a new company" and "Delete a company" plus insert and delete on the table `Company`, which the permission set `Company - Edit` holds. Neither Repro Kit set grants them. Create Company, Import from File and Delete Company check this first and say so before anything is collected or written. Checked in a 29.1 container with D365 BASIC plus these rights and with D365 BUS FULL ACCESS; a user with only Modify on `Company` (D365 TEAM MEMBER) is not tested.

## Pages

- **Repro Kits** (list, the register): New Kit, Collect and Preview, Create Company, Open Company, Delete Company, Delete Expired Companies, Export to File, Import from File, Show Log. The fields Keep, Delete After and Anonymize on Export are in the list.
- **Repro Kit** (card): the same actions plus Choose Record and Personal Fields, the entry pack switches and the company data.
- **Repro Kit Tables** (preview and result): table, records, reason, truncated, copied, failed.
- **Repro Kit Import Check**: what differs between the file and the environment, shown before anything is written.
- **Repro Kit Log**: the steps of the last collection.
- **Repro Kit Personal Fields**: the fields that are replaced in the file, with Keep and Replace.
- **Repro Kit Findings** (from step 4): what is missing or different, in plain language.
- **Repro Kit Rules** (from step 5): include a table completely, exclude a table, include a large table with a filter, entry packs, neutralize rules. Import and export as file.

## Verified Platform Facts

Checked with a throwaway Cloud-target app on Business Central 29.1 (sandbox container, German version) and in the 29.1 base application source.

| Question | Result |
|---|---|
| Create and delete a company from a Cloud-target app | Works (`Company.Insert(false)`, `Company.Delete(false)`), also with `IsSaaS() = true`. The base application does the same in `Assisted Company Setup.CreateNewCompany`; the standard Companies page deletes in SaaS except for the last company. |
| Insert into the new company before anyone opened it | Works. 11 of 11 records copied with `Insert(false, true)`, all found again by the source `SystemId`. |
| System fields in table `Field` | Listed (9 rows from number 2000000000 for the tested table). Exclude by number, set `SystemId` explicitly. |
| `Table Relations Metadata` with Cloud target | Usable, 16,251 rows. Conditional relations are exposed (`Relation No.`, `Condition No.`, `Condition Type` CONST or FILTER, `Condition Field No.`, `Condition Value`). `where(X = field(Y))` filters are **not** exposed: sales line "Document No." only shows sales header "No.". |
| `Table Information` with Cloud target | Not usable (scope OnPrem, compiler error AL0296). |
| Census with `RecordRef.Count()` | 1,929 company tables, no failures, 22 seconds in the demo company. 467 tables with data, 465 of them with at most 2,000 records (26,037 records in total). |
| Run code in the new company after the copy | Copied data intact. Company initialization did not run in that session type (`Source Code Setup` empty). |
| `CopyCompany` | Only called inside the report "Copy Company". Not used. |
| `Data Sensitivity` (data classification) with Cloud target | Not usable (scope OnPrem, compiler error AL0296). Personal fields are recognized by their name. |
| Insert into ledger tables of the new company | Works with SUPER for G/L, customer, vendor, item ledger, item application and value entries and the detailed customer and vendor entries (50 of 50 records each). The base application permission sets only grant indirect insert on them. |
| Entry numbers after copying entries | Item ledger, value, item application and warehouse entries: number sequence per company, created from the highest entry number and moved forward when it is behind the table. Customer and vendor ledger entries: number of the next G/L entry, so the G/L entry table decides. |

Still open:
- First interactive sign-in to a repro company in the web client (does company initialization run and leave the copied setup alone?). Check manually in step 1.
- Company creation inside a rolled-back test: the container test runner could not connect, not verified. The tests that create a company use `AutoCommit` and clean up themselves.
- Real Business Central online: permissions of a normal user for creating and deleting a company and for inserting into ledger tables. In a container the company permissions are checked (see Safety), online the license also limits what a user may do. Permission sets that are assigned for one company only do not apply in the new company and are not tested.
- Small bug fix, later: records that other apps reject on insert (found: table "Expense" 6900, 62 of 72 records with status Released are refused, copy and import). Idea: insert with the accepted status first and set the real status afterwards, per table. Only the first error text per table is kept, so a full list of affected tables needs a census over a bigger kit.

## Known Limits (must be shown, not hidden)

- Not copied: users, permissions, secrets in isolated storage, tables without company scope, media.
- Ledgers are only copied through the entry packs: inventory entries of the items the kit uses and open customer and vendor entries. G/L entries (the last one aside), VAT entries, bank entries, registers, posted documents, reservation and item tracking entries are never copied. The sub ledger does not match the general ledger, cost adjustment and posting inventory cost to G/L are not meaningful, an application cannot be undone when the other entry was closed, statistics beyond balance and open items are wrong. Entries point to documents and source numbers that are not in the kit.
- An item, customer or vendor only gets entries when the kit uses it. A record that a line in a small table points to is found one level below a record of the kit, not deeper. When the lines are a small table and the items are not, the items of the lines are not in the kit at all (records of small tables are no starting points) and get no entries.
- Writing ledger tables needs direct insert permission on them. SUPER has it, the standard permission sets only grant indirect insert. Without it the tables are listed with failed records.
- Tables that cannot be read are skipped (no read permission, or the session that opened the table stopped). The kit lists them with the reason Skipped.
- A detail table is only searched when the relation field is the first field of a key.
- Apps missing in the target lose their tables, fields and logic. The check before import lists them.
- A kit is deliberately partial and inserted without triggers. Reports and totals are not meaningful in a repro company.
- The size rule also brings personal data (employees, bank accounts) and interface setups with live addresses. Anonymization on export replaces names, street addresses, e-mail addresses, phone numbers, bank data, identity numbers and user names in the kit file, recognized by the field name, user names also by the table a field points to. A user name is the only value that is replaced in keys and references as well, the same way everywhere. BLOB fields are left empty. Not replaced: other numbers and codes that identify a record, post code and city, free text, and names in fields the rules do not recognize (see [history/step-3.md](history/step-3.md)). A company created in the same environment is an exact copy. Until neutralizing (step 4) exists, interface setups are copied as they are. A test system copied from production holds the same personal data as production.
- Creating or deleting a company needs rights the standard sets for normal users do not have, see Safety. The new company is filled with the permissions of the user, so a table the user may not insert into stays empty there.
- Timestamps (`SystemCreatedAt` and so on) are set by the platform on insert.
- `Insert(false, true)` skips the table triggers, but database trigger events of other apps still run and can reject a record. Found in step 2: the table "Expense" (6900) refuses expenses whose expense report has the status Released ("Status must be equal to 'Open'"). 62 of 72 records of the demo company were not imported. The first error text per table is shown in "Skip Reason" of the kit table line, the number in "No. of Failed Records". Such records are not retried in another order.

## Steps

The work orders of steps 1 to 3 are kept in [history](history/) as a record. They are not updated.

0. Spike: done, see "Verified Platform Facts".
1. **Core in one environment** (done): collect from a root record, preview, copy into a new company in the same database, register, delete. See [history/step-1.md](history/step-1.md).
2. **Kit file** (done, published as version 0.1.0.0): export and import (zip with manifest and one file per table), compatibility check, BLOB, DateFormula, Duration, report of missing tables and fields. See [history/step-2.md](history/step-2.md).
3. **Anonymization on export and entry packs** (done): personal data is replaced when the kit file is written, the same way in every table. Selectable packs copy the inventory entries of the items in the kit and the open customer and vendor entries. See [history/step-3.md](history/step-3.md).
4. **Findings and neutralizing**: FlowField comparison (FlowFields of the collected records are calculated in the source, stored in the kit and compared after import, for example inventory 12 in the source and 0 in the kit), neutralize rules, user mapping (setup of the reporting user applied to the test user).
5. **Rules**: rule table with file import and export (tables, anonymization fields, further entry packs).
6. **Production**: Business Central online permissions, company-related rows in shared tables (feature switches, application area).
7. Optional: interface for scripts and agents (one facade with JSON in and out, web service, dry run).
8. Release: README, changelog, repository list, blog post (the repository is public, announcement pending).

## Decisions

Confirmed by the owner: own app in an own repository, name Repro Kit, id range 98500-98599 (tests 98600-98649), repository private during the first two steps and public since version 0.1.0.0, users before agents.

Proposed defaults, not confirmed yet:
1. Only "new empty company" as import target.
2. Threshold 2,000 records, entry tables excluded from the size rule.
3. Anonymization on export exists (step 3) and is on by default. The README warns about personal data, the app does not block a kit from production.
4. Blank endpoint and credential fields by default from step 4.
5. Inventory and balances: entry packs in step 3, report as finding in step 4.
