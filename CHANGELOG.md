# Changelog

## Unreleased

### Step 2: kit file

- Action **Export to File** (list and card) writes a `.reprokit` zip with a manifest and one JSON file per table.
- Action **Import from File** (list) checks the file against the environment, creates a new `REPRO-` company and imports the records. Blocking: another major version of the base application, a kit that already has a company. Warnings: other country, apps with another version or missing, missing tables and fields (skipped and counted).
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
