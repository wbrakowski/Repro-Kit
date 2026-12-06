# Repro Kit for Business Central

Reproduce a scenario from one Business Central environment in another one.

You pick a record, for example a sales order that behaves strangely. Repro Kit collects that record together with everything it needs to behave the same way (lines, customer, items, setup, posting groups, number series, dimensions) and puts it into a **new, separate company**. You can do that in the same environment or send the kit as a file to another environment. When you are done, Repro Kit deletes the company again. Existing companies are never changed.

**Status:** early development. Steps 1 and 2 work: collect, preview, copy into a new company, delete it again, and export and import a kit file between environments. Findings, neutralizing and rules are not there yet. See [docs/concept.md](docs/concept.md) for the design, [docs/step-1.md](docs/step-1.md) and [docs/step-2.md](docs/step-2.md) for the deliverables and [CHANGELOG.md](CHANGELOG.md) for what changed.

**Important:** for illustration purposes only, without warranty. Use at your own risk.

## How to use it

### In one environment

1. Open **Repro Kits** and choose **New Kit**. Enter a code, the table of the record and a filter that selects at most 50 records. **Choose Record** lets you pick the root record from the list of the root table.
2. Choose **Collect and Preview**. The collection runs in a session of its own and the dialog shows the current step. The page then lists every table with the number of records and the reason (root, reference, detail, small table, dimension set, skipped).
3. Choose **Create Company**. A company named `REPRO-` plus the kit code is created and the records are copied into it.
4. Choose **Open Company** to work in it, and **Delete Company** when you are done. Only companies created by Repro Kit can be deleted.

![A collected kit with its tables](docs/images/02-kit-collected.png)

![The progress dialog while the kit is collected](docs/images/08-collect-progress.png)

If tables could not be read, a message tells how many and why: no read permission, or the session that read the table stopped. These tables are not part of the kit and show the reason Skipped in the preview.

**Show Log** in the list shows the steps of the last collection. After a failed collection the last entry shows where it stopped.

![The log of a collection](docs/images/09-log.png)

Creating and deleting companies is refused in a Business Central online production environment.

### Between two environments

1. In the source environment open the kit and choose **Export to File** (in the action menu behind the three dots). The browser downloads `<code>.reprokit`.
2. In the target environment open **Repro Kits** and choose **Import from File**.

![Import from File in the action menu](docs/images/03-import-menu.png)

3. Repro Kit checks the file against the target environment before anything is written. A different major version of the base application blocks the import. Missing apps, tables and fields are warnings: the affected parts are skipped and counted.

![The import check with two warnings](docs/images/04-import-check.png)

4. After you confirm, a new company `REPRO-<code>` is created and the records are imported table by table.

![The progress dialog](docs/images/05-import-progress.png)

![The register after the import](docs/images/06-imported.png)

5. Open the company. The data is there, and the document behaves like in the source, here a released sales order with the customer statistics.

![The imported sales order in the new company](docs/images/07-new-company.png)

An imported kit has no data in the environment itself, only in the file. Collect, export and create company are therefore switched off for it. To get a new company, import the file again.

### What the kit file contains

A zip file with `manifest.json` and one JSON file per table. The manifest records the Business Central version, the country, the installed apps with versions, the root record and, per table, the fields and the number of records. BLOB fields are stored as Base64. Media and record ID fields are not exported.

## Known limits

- Records that another app rejects on insert are not imported. The number is shown per table in the kit table lines, with the first error text in **Skip Reason**. Example: the table `Expense` of the Expense Management app refuses expenses whose report is already released.
- Tables that cannot be read are skipped, for example without read permission, or tables of an app whose session stops when the table is opened. The kit lists them with the reason Skipped, their data is missing in the kit.
- A child table is only searched when the relation field is the first field of a key. Other child tables are not scanned and are logged as skipped.
- Not copied: users, permissions, secrets in isolated storage, tables without company scope, media, ledgers and therefore inventory and balances.
- Apps missing in the target lose their tables, fields and logic. The import check lists them.
- A kit is deliberately partial and inserted without triggers. Reports and totals are not meaningful in a repro company.
- The kit can contain personal data (employees, bank accounts) and setups with live addresses. Use kits from test systems only until neutralizing and anonymization exist.

The full list is in [docs/concept.md](docs/concept.md).

## Planned features

- List of differences after import, for example inventory that was not copied
- Neutralize rules for interfaces and mail setup, user mapping
- Rules as data: include a table completely, exclude a table, entry packs
- Anonymization

## Technical details

- Business Central 29.0 or later, target Cloud (also runs on-premises)
- Object ID range 98500 to 98599, tests 98600 to 98649
- Namespace `ReproKit`
- No dependencies besides the Microsoft base application
- Tested in the web client with Business Central 29.1 containers (German), including an environment with many third-party apps
- Collecting starts background sessions (`StartSession`), which needs a Business Central environment that allows them. In a test run, sessions are not possible: the test app switches to the calling session through the event `OnBeforeCollect`.

## Repository layout

- `app/`: the extension
- `test/`: automated tests (AL Test Toolkit)
- `docs/`: concept, work orders and the screenshots used here

Open `Repro-Kit.code-workspace` in VS Code to work on both projects.

## Related tools

- [Record-Deletion-Tool](https://github.com/wbrakowski/Record-Deletion-Tool): bulk deletion, backups and anonymization for sandboxes
