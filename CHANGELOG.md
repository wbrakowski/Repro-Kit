# Changelog

## 0.3.0.0 (2026-12-07)

The compiled app in the repository root is this version. A file written by an older version still imports.

- **No company without a marker.** The marker that tells a repro company apart was written after the company had been saved. When writing it failed, for example for a user with **Repro Kit - Collect** who may create companies through another permission set, the company stayed without a marker: **Delete Company** refused it and **Create Company** said the kit already has a company. The company, the marker and the register entry are now saved together or not at all.
- **Missing permissions are named first.** **Create Company**, **Import from File** and **Delete Company** check the permission to create and delete companies and the permission set **Repro Kit** before anything is collected or written, and say which of the two is missing. The import check lists it as a blocking line. Before, a kit was collected first and the action failed afterwards with a general permission error.
- **Which permissions create a company.** Checked with tests: the permission set **Repro Kit** together with the system permissions "Create a new company" and "Delete a company" and insert and delete permission on the table `Company`. Insert permission on the table alone is not enough. Microsoft's set `Company - Edit` holds them, and standard sets such as `D365 BUS FULL ACCESS` include it. The README lists the sets.
- Five more tests, 100 tests: create and delete a company with `D365 BASIC` plus the company permissions and with `D365 BUS FULL ACCESS`, no company is left behind when the marker cannot be written (once through missing permission, once through an error on insert), and records of a table without insert permission are counted as failed. Not covered: Business Central online and permission sets that are assigned for one company only.

## 0.2.2.0 (2026-12-07)

- **Export and import check without a wide permission set.** Writing a kit file and checking a file before the import read the list of installed apps. The permission sets **Repro Kit** and **Repro Kit - Collect** did not grant this, so a user who had only one of them and a basic permission set got a permission error. Both sets now include read permission on the installed apps.
- **Repro Kit** includes **Repro Kit - Collect** instead of repeating its lines. The permissions are the same as before.
- **Tests with lowered permissions.** Seven tests run with **Repro Kit - Collect** or **Repro Kit** as the only permission set of the app. Besides that the test user has two things that a basic permission set gives every user (run all objects, read the list of companies) and may read the test tables. Covered: collecting and writing a kit file, checking a file before the import, the page **Repro Kit Personal Fields** with the actions **Keep** and **Replace** disabled and enabled, that creating a company fails without insert permission on the list of companies, and an entry pack with and without a table that cannot be read. Not covered: the execute lines of the permission sets, collecting in a session of its own with lowered permissions (a test cannot start sessions), and creating a company as a user without SUPER.

## 0.2.1.0 (2026-12-07)

Corrections from the review of version 0.2.0.0, most of them for the anonymization. A file written by 0.2.0.0 still imports.

### Anonymization

- **User names are replaced.** The user id stayed in every ledger entry of an anonymized file, because the field name ends with "id". A field now counts as a user name when it points to the user table or to a field that holds a user name, or when its name contains "User ID" or "User Name". This is the one value that is also replaced in primary keys and in references to them (the user setup and every field that points to it): the same name gets the same replacement everywhere, so the records still fit together after the import. A keep rule is refused for such a field, because keeping one side would break the link. A field with less than 17 characters gets a shorter replacement without the mark `ANON-`.
- **BLOB fields are left empty** in an anonymized file. Their content cannot be checked. A BLOB is listed on the page **Repro Kit Personal Fields** and can be kept with a rule.
- **Letters in phone and identity numbers** are replaced by other letters, digits by other digits. Before, only the digits changed, so a tax code with letters or a name typed into a phone field stayed readable. An IBAN keeps its letters.
- **Description of the G/L entry** that comes with the open entries is replaced, like the descriptions of customer and vendor entries.
- **Manifest:** an anonymized file no longer contains the description of the kit and the root filter. The name of the source company is replaced the same way as in the tables.
- **Kept fields are visible.** A file with keep rules still says anonymized, but the manifest now names the kept fields per table, the import check warns about them, and the export tells how many fields were kept. Keep rules hold for the whole environment, the messages say so.
- **E-mail addresses** get the same replacement in a long and in a short field, and stay upper case in a Code field.
- The tooltip of **Anonymize on Export** says what really happens: street addresses are replaced, post code, city and country stay.

### Other corrections

- **Upgrade:** the step that switches **Anonymize on Export** on for kits from before 0.2 now uses an upgrade tag. Version 0.2.0.0 ran the step without a tag, so for the first upgrade the version decides once whether the step is still needed. A kit that was switched off on purpose under 0.2.0.0 stays off. A new installation sets the tag at once.
- The kit list shows **Anonymize on Export** only for kits of the environment. An imported kit cannot be exported.
- **Repro Kit - Collect** can read the rules for personal fields but not change them. The actions **Keep** and **Replace** are disabled without write permission.
- Entry packs: the detailed entries of many ledger entries are read in blocks of 200 instead of one query per entry. When several items are above the limit of 10,000 entries, the note counts them instead of naming only the first one. When the kit is full before the entry packs start, a record without entries no longer marks its tables as truncated. Once a pack did not fit, the tables of the records that follow are still marked without a look at their entries. When a pack is left out because a table cannot be read, the other tables of the pack say so.
- Collector: when a record has more than 1,000 lines in a small table, the table line is marked and says that only the first 1,000 lines were checked for the entry packs. Before, the items of the other lines silently got no entries. Only fields that point to an item, customer or vendor are read for this check.
- The tooltip of **Include Open Entries** names the one G/L entry the pack takes.
- The codeunits for anonymization, entry packs and upgrade are internal.
- Tests remove exactly the companies and kits they created instead of every company that starts with `REPRO-TEST` and every kit that starts with `T`. 18 more tests, 87 tests.
- Added after the release, test app only: a test that writes real ledger entries. It takes the first item with item ledger entries in the company the tests run in, preferably one whose vendor has open entries, collects it with both entry packs and creates a company from the kit. For every standard pack table the new company must hold as many records as the kit, and no record may have failed. The item ledger and value entries of the item and the application entries of its first item ledger entry are also compared with the source company. When the vendor of the item has open entries, they are compared with the source company too, and the vendor must have at least one detailed entry in the new company. When open entries were written, the last G/L entry of the source company must be there. The customer entries are only compared between kit and company. Then the company is deleted. Apart from the kit itself nothing is changed in the source company. A table without records in the kit is compared empty, in the demo company that is the warehouse entries. Without an item with ledger entries the test does nothing. 88 tests.

## 0.2.0.0 (2026-12-07)

Kit files are anonymized by default, and a kit can bring the inventory and the open entries of the records it uses. Upgrading from 0.1.0.0 keeps the kit register and switches **Anonymize on Export** on for the kits that exist.

- Two page tests for the kit card and the page **Repro Kit Personal Fields**, 69 tests.
- Kit card: the switches for the entry packs and the anonymization are in **General**, the table list follows directly and **Company** comes last. The web client only opens the first groups of a card, so with groups of their own the switches and the table list were collapsed. A kit of this environment shows **Anonymize on Export**, an imported kit shows **Anonymized** instead.
- New screenshots in the README for the kit card, the entry pack lines, the personal fields and the imported company.
- Anonymization: a field with "representative" in its name counts as a name, like "name" and "contact". Found in the company information, where the VAT representative kept the name of a person.

### Step 3: entry packs

- Two new fields on the kit, both off by default. **Include Inventory** takes the item ledger, value, item application and warehouse entries of the items the kit uses, so these items have their quantity on hand and their cost in the new company. **Include Open Entries** takes the open customer and vendor ledger entries of the customers and vendors the kit uses, together with their detailed entries, so balance, remaining amounts and due dates match the source.
- An item, customer or vendor is used when the kit took it as root, reference or detail, or when such a record or one of its lines points to it. Records that are only in the kit because their table is small get no entries, otherwise a small company would bring its whole ledger.
- All or nothing per record: an item with more than 10,000 entries in one table gets none and is named in the note of the table line. When the kit limit of 100,000 records is reached, the remaining records get nothing and the table lines are marked as truncated. A pack with a table the user cannot read is left out as a whole.
- Entries keep their entry numbers. The open entries pack also takes the last G/L entry, because customer and vendor entries get the number of the next G/L entry. Without it a newly posted invoice could ask for a number that a copied entry already has.
- The packs are part of the collection, so they apply to the preview, to **Create Company** and to the kit file. The table list shows the records with the reason **Entry Pack**. The manifest names the packs of a file.
- Checked with a sales order of the demo company: quantity on hand, cost amount and customer balance are the same in the copy, directly and through an anonymized kit file. The order ships and invoices in the copy, the new entries get free numbers and the cost of the shipment is right.
- Not copied: G/L entries (one aside), VAT entries, bank entries, registers, posted documents, reservation and item tracking entries. The sub ledger does not match the general ledger in a repro company. Writing ledger tables needs direct insert permission on them (SUPER has it, the standard permission sets do not).
- 11 more tests, 67 tests.

### Step 3: anonymization on export

- New field **Anonymize on Export** on the kit, switched on for new kits and, through upgrade code, for existing ones. When the kit file is written, names, addresses, e-mail addresses, phone numbers, bank data and identity numbers are replaced. The same value gets the same replacement in every table of the file, so records still fit together. The replacement is derived from a secret random value per file and cannot be traced back. Switching the field off asks for a confirmation.
- The fields are recognized by their name and type, not by a table list, so tables of other apps are covered as well. Only Text and Code fields outside the primary key that do not point to the key of another record are replaced. A plain "Name" only counts in a table that also has an address, e-mail, phone, bank or identity field, or with a word like customer or ship-to in it.
- What stays the same: which values are equal, which are empty, the length, and the shape of phone, bank and identity numbers (only the digits change). E-mail addresses end with `@example.com`.
- New page **Repro Kit Personal Fields** (action **Personal Fields** on the kit card): shows which fields of the collected tables are replaced and why. **Keep** leaves the real values of a field in the file, **Replace** adds a field that was not recognized. Both are stored as a rule for the environment.
- The manifest says whether a file is anonymized and which fields were replaced. An anonymized file does not name the user who created it. The import check warns when a file is not anonymized, and the register shows **Anonymized** for an imported kit.
- **Create Company** in the same environment is not affected, it stays an exact copy.
- 15 more tests, 56 tests.

Not replaced: numbers and codes that identify a record (customer number, user id), post code and city, free text such as descriptions and comments, BLOB contents, dates, amounts. See [docs/history/step-3.md](docs/history/step-3.md).

## 0.1.0.0 (2026-12-06)

First public version. The compiled app is in the repository root. The sections below follow the order of development, newest first.

### Import is not restricted to the same version

- A kit file from another Business Central version now imports with a warning instead of being blocked. Missing apps, other app versions, missing tables and fields or other field types were warnings already. Only a kit code that is in use with a company blocks.
- MIT license, description and URL in app.json, README focused on reproducing errors from QA or production in a local container.
- New tests for the check (other version, missing app, other field type) and for the log, 41 tests.

### Collect in sessions of their own

- Collect, Export and Create Company collect in a background session. The web client session only waits and shows the current step, so a collection that stops no longer ends the user session.
- The tables of the company are counted in short sessions of 200 tables. A table whose session stops is skipped, the next session continues behind it. The kit shows such tables with the reason Skipped, and a message lists how many tables were skipped.
- Table relations with conditions are checked against the real record instead of an inserted temporary record. Inserting one ran the insert subscribers of other apps, for example one on Default Dimension that deletes records, and ended the session.
- A child table is only read when the filter hits the first field of a key. Other tables are logged as skipped instead of being scanned.
- Reads of small tables are bounded by the table size limit, entry tables are not taken whole, and the kit limit also applies to small tables.
- **Show Log** in the list shows the steps of the last collection, the last entry shows where a collection stopped.
- Tests collect in the calling session through an event, 37 tests.

### Step 2: kit file

- Action **Export to File** (list and card) writes a `.reprokit` zip with a manifest and one JSON file per table.
- Action **Import from File** (list) checks the file against the environment, creates a new `REPRO-` company and imports the records. Blocking: a kit that already has a company. Warnings: other version (blocking at first, see above), other country, apps with another version or missing, missing tables and fields (skipped and counted).
- Origin (collected or imported) and source environment in the register.
- The first write error of a table is kept in **Skip Reason**, the number of rejected records in **No. of Failed Records**.
- An imported kit cannot be collected, exported or created again from local data. The actions are switched off for it and refuse with a clear text.
- Create Company, Open Company and Delete Company are only enabled when they apply to the kit.
- 15 more tests (value converter, exporter, importer, imported kits).

![Import check with warnings](docs/images/04-import-check.png)

![Progress dialog during the import](docs/images/05-import-progress.png)

![The imported kit in the register](docs/images/06-imported.png)

Checked in the web client with Business Central 29.1 containers, including an environment with many third-party apps: 24,849 of 25,732 records imported without a failed record, the rest was skipped because its table does not exist in the target.

### Step 1: collect and copy

- Register of kits, collector (size rule, relation rule, dimension sets), preview per table, copy into a new `REPRO-` company, delete with checks, delete expired companies.
- Permission sets `Repro Kit` and `Repro Kit - Collect`.
- Action **Choose Record** on the kit card: pick the root record from the list page of the root table.
- Test app with 22 tests for the collector, the company handling and the card.

![A collected kit](docs/images/02-kit-collected.png)

### Known issue

- Records that another app rejects on insert are not imported (found: table `Expense`, 62 of 72 records). See "Known limits" in [docs/concept.md](docs/concept.md).
