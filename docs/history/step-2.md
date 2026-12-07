# Step 2: Kit File

> Historical work order, kept as a record of how the app was built. It is not updated. The current state is in [README.md](../../README.md) and [concept.md](../concept.md).

Read `concept.md`, `step-1.md` and `.github/copilot-instructions.md` first. This step lets a kit travel: export the collected records of a kit into one file, import that file in another environment into a new repro company. Findings, neutralizing, rules and anonymization stay out (steps 3 to 5).

## File Format

One zip file `<kit code>.reprokit` containing:
- `manifest.json`: format version, kit code and description, created at and by, source company name, Business Central version and country, installed apps (id, name, publisher, version), root table id and filter text, list of tables (id, name, number of records, file name, field numbers with name and type).
- `tables/<table id>.json`: one file per table, an array of records. A record is an object that maps the field number (as text) to the value (text or `null`).

Value rules (culture-invariant, independent of the language of the user)
- Integer, Decimal, Boolean, Code, Text, Guid, Option and Enum (as integer): `Format(Value, 0, 9)` (XML format).
- Date, Time, DateTime: XML format as well.
- DateFormula and Duration: XML format of the value; read back with `Evaluate(..., 9)`. A test must prove both survive a round trip.
- BLOB: Base64 text (`Base64 Convert`). Media, MediaSet and RecordId stay excluded and are listed in the manifest as not exported.
- `SystemId` is written as a normal field (number 2000000000) and set explicitly on import, as in step 1.
- Not exported: field class FlowField and FlowFilter, field numbers from 2000000001.

## Objects (app, ids continue after step 1)

Codeunits
- `Repro Kit Exporter`: writes the zip with `Data Compression` into a `TempBlob`; uses the collected records of the kit (collect again inside the call, like Create Company does). One table file at a time so memory stays low.
- `Repro Kit Importer`: reads the zip, parses the manifest, runs the compatibility check, creates the register entry and the company, writes the records.
- `Repro Kit Value Converter`: field value to text and back (the rules above). Used by exporter, importer and tests.
- `Repro Kit Compatibility`: compares the manifest with the target environment and returns a result with lines (table or field missing, app missing, version differs).

Changes to existing objects
- `Repro Kit` register: new field Origin (enum: Collected, Imported) and Source Environment (Text[250], filled on import from the manifest).
- `Repro Kits` list: actions Export to File (download) and Import from File (upload dialog). The card gets the same actions.
- `Repro Kit Record Writer`: the field copy in `InsertCopy` stays as is for step 1. The importer fills the target `RecordRef` from text values through the converter and shares the insert logic (`Insert(false, true)` with `SystemId`) instead of duplicating it.

Pages
- `Repro Kit Import Check` (list part or dialog): shows the compatibility lines before anything is written. The user confirms or cancels.

Permission sets: the existing two get the new objects. Export needs read access to the collected tables; import needs the same rights as Create Company.

## Behavior

Export
1. Kit must be `Collected` or `Company Created`; otherwise collect first.
2. Build manifest and table files, download the zip through `DownloadFromStream`.
3. Records of tables the user cannot read are not in the kit already (listed as skipped in step 1).

Import
1. The user picks a file (`UploadIntoStream`). Errors for: not a zip, no manifest, unknown format version.
2. Compatibility check, shown in the check page:
   - **Blocks**: the kit code is used by another kit with a company; production check as in step 1.
   - **Warns**: a different Business Central version, country differs, an app of the manifest is missing or has another version, a table or field of the file does not exist in the target. Those tables and fields are skipped and counted.
3. After confirmation: create the register entry (Origin Imported, new Kit Id), create the company with the step 1 code (name `REPRO-<kit code>`, marker), write the records table by table with a commit per table. Count written, skipped and failed records per table in `Repro Kit Table`.
4. Status `Company Created`. Same delete rules as in step 1.

## Tests (test app, ids continue after step 1)

Value converter (no database needed)
- Round trip for Integer, Decimal, Boolean, Date, Time, DateTime, Guid, Code, Option, Enum, DateFormula, Duration, BLOB (including a non-ASCII text). The same results with the session language set to German and to English.
- A BLOB of 1 MB survives.

Export and import
- Export of a small kit: manifest lists the tables, the number of records per file matches the register.
- Import into a new company in the same environment (the container has one environment only): records equal the source, `SystemId` equal, DateFormula and Duration equal. Uses `[TransactionModel(TransactionModel::AutoCommit)]`, removes a leftover `REPRO-TEST...` company at the start, deletes its company at the end.
- A manifest with a different major version only warns.
- A file with an unknown table or field: skipped and counted, rest imported.
- Not a zip and a zip without manifest: own error texts.

Not covered: real transfer between two environments (done by hand, see below), pages.

## Manual Check at the End

Export a kit for one sales order from the demo company, delete its repro company, import the file again, open the sales order in the new company and release it. Then check with a second container (another BC version if one is at hand) that the import blocks as designed. Add what fails or differs to `concept.md` ("Still open" and "Known Limits").

Result (done in the web client with two containers, BC 29.1 DE both): the kit exported in the second container (432 tables, 16,741 records) was imported in the first one into `REPRO-EXP1` (432 tables, 16,679 records). The company opens, the sales orders and the customer statistics are there, a sales order can be released. The 62 missing records are all in the table "Expense" (6900), see "Known Limits" in `concept.md`. A second import of the same file is blocked while the kit still has its company. The check against another major version was covered by the unit test only, no second BC version was at hand.

## Deviations from this Work Order

- "Import from File" exists on the list only, "Export to File" on the list and on the card.
- The manifest also has `reason` and `truncated` per table, so the register of the importing side shows the same reasons as the source.
- The first write error of a table is stored in "Skip Reason" of its kit table line.

## Not in This Step

Findings page, neutralizing, user mapping, rules, anonymization, importing into existing companies, an interface for scripts or agents. Do not add them early.
