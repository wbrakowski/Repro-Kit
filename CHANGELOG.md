# Changelog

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
