# Repro Kit for Business Central

**Reproduce an error from one Business Central environment in another one.** A customer reports a posting that fails, a document that calculates wrongly, a page that behaves strangely. In the QA or production environment you must not experiment, and a copy of the whole database is too big, too slow or not allowed. With Repro Kit you take just the affected record and everything it needs, send it as a file and recreate it in a local Docker container or a sandbox, where you can debug it.

You pick a record, for example a sales order that behaves strangely. Repro Kit collects that record together with everything it needs to behave the same way (lines, customer, items, setup, posting groups, number series, dimensions, the data of installed apps) and writes it to a **kit file**. In the target environment you import the file into a **new, separate company**. When you are done, Repro Kit deletes the company again. Existing companies are never changed.

Typical use:

1. In the environment where the error occurs: create a kit for the affected document and **Export to File**. If that environment holds real data, read [Personal data](#personal-data) first.
2. In your local container: **Import from File**, open the new company `REPRO-<code>` and debug.
3. **Delete Company** when the error is found.

The environments do not have to match. Another Business Central version, another country, missing apps or other app versions do not block the import. The check lists what differs and the affected tables and fields are skipped. The kit also works inside one environment, without a file.

**Status:** early development. Collecting (in background sessions with progress and log), preview, copying into a new company, deleting it again, export and import of kit files, anonymization of the kit file and entry packs for inventory and open entries work. Findings, neutralizing and rules are not there yet. See [docs/concept.md](docs/concept.md) for the design and [CHANGELOG.md](CHANGELOG.md) for what changed.

**Important:** use at your own risk, without warranty (see [LICENSE](LICENSE)). A kit file is anonymized by default: names, addresses, e-mail addresses, phone numbers, bank data, identity numbers and user names are replaced. It still contains the business data of the source environment, and the anonymization has limits. Handle the file with care and see [Personal data](#personal-data) before you take a kit out of an environment.

## Installation

The compiled app is in the repository root: `Waldemar Brakowski_Repro Kit_0.3.0.0.app` (Business Central 29.0 or later).

- Business Central online or a container: open **Extension Management**, choose **Manage**, **Upload Extension** and select the file. This also upgrades an installed older version.
- On-premises with PowerShell:

```powershell
Publish-NAVApp -ServerInstance BC -Path ".\Waldemar Brakowski_Repro Kit_0.3.0.0.app" -SkipVerification
Sync-NAVApp -ServerInstance BC -Name "Repro Kit" -Version 0.3.0.0
Install-NAVApp -ServerInstance BC -Name "Repro Kit" -Version 0.3.0.0
```

When an older version is installed, run `Start-NAVAppDataUpgrade -ServerInstance BC -Name "Repro Kit" -Version 0.3.0.0` instead of `Install-NAVApp`. The kits you have stay. Coming from 0.1.0.0, **Anonymize on Export** is switched on for them. Coming from 0.2.0.0 or later, it stays the way you set it.

Then assign the permission set `Repro Kit` (all functions of the app) or `Repro Kit - Collect` (collect, preview and export; it is not enough to create a repro company or to change the rules for personal fields).

Creating and deleting a repro company (**Create Company**, **Import from File**, **Delete Company**) also needs the permission to create and delete companies, which neither permission set grants:

- That is the system permissions "Create a new company" and "Delete a company" together with insert and delete permission on the table `Company`. Insert permission on the table alone is not enough.
- Microsoft's permission set `Company - Edit` holds them. According to the source of Business Central 29.1 these assignable standard sets include it: `D365 BUS FULL ACCESS`, `D365 BUS PREMIUM`, `D365 FULL ACCESS`, `D365 SETUP`, `D365 FINANCE`, `D365 FIN. & PURCH.`, `D365 BASIC ISV`, `D365 AUTOMATION`, `SECURITY` and `System App - Admin`. `D365 BASIC` and `D365 TEAM MEMBER` do not. SUPER has everything.
- Without the permission the three actions say so before anything is collected or written.
- The new company is filled with your own permissions. A table you may not insert into stays empty there, and its records are counted in **No. of Failed Records** of the table line.

![Create Company for a user with Repro Kit and D365 BASIC, but without the company permissions](docs/images/12-no-company-permission.png)

Checked with automated tests in a Business Central 29.1 container: with `D365 BASIC` plus the company permissions and with `D365 BUS FULL ACCESS`, each together with `Repro Kit`. Not checked: Business Central online, where the license also limits what a user may do, and permission sets that are assigned for one company only, because they do not apply in the new company.

Install it in every environment that takes part: where the error occurs and where you want to reproduce it. To build it yourself, open `Repro-Kit.code-workspace` in VS Code with the AL Language extension. The app in `test` is only needed for development.

## How to use it

### In one environment

1. Open **Repro Kits** and choose **New Kit**. Enter a code, the table of the record and a filter that selects at most 50 records. **Choose Record** lets you pick the root record from the list of the root table.
2. Choose **Collect and Preview**. The collection runs in a session of its own and the dialog shows the current step. The page then lists every table with the number of records and the reason (root, reference, detail, small table, dimension set, entry pack, skipped).
3. Choose **Create Company**. A company named `REPRO-` plus the kit code is created and the records are copied into it.
4. Choose **Open Company** to work in it, and **Delete Company** when you are done. Only companies created by Repro Kit can be deleted.

![The kit card with the entry pack switches and Anonymize on Export](docs/images/01-kit-card.png)

![A collected kit with its tables](docs/images/02-kit-collected.png)

![The progress dialog while the kit is collected](docs/images/08-collect-progress.png)

If tables could not be read, a message tells how many and why: no read permission, or the session that read the table stopped. These tables are not part of the kit and show the reason Skipped in the preview.

**Show Log** in the list shows the steps of the last collection. After a failed collection the last entry shows where it stopped.

![The log of a collection](docs/images/09-log.png)

Creating and deleting companies is refused in a Business Central online production environment.

### Inventory and open entries

A kit does not copy ledgers. A sales order therefore arrives with items that have no stock and a customer without a balance. When the error needs them, switch on a pack on the kit card before you collect:

- **Include Inventory** takes the item ledger, value, item application and warehouse entries of the items the kit uses. These items then have their quantity on hand and their cost in the new company.
- **Include Open Entries** takes the open ledger entries of the customers and vendors the kit uses, with their detailed entries. Balance, remaining amounts and due dates then match the source.

Only the records the kit uses get entries: the items on the lines of your order, not every item that is in the kit because the item table is small. An item gets all of its entries or none. With more than 10,000 entries in one table it gets none, and the note of the table line names it. The entries keep their numbers, and the preview shows them with the reason Entry Pack.

![The table lines of a kit with both packs: the entries of one item and one customer](docs/images/11-entry-pack-lines.png)

The packs do not copy G/L entries, VAT entries, bank entries or posted documents. You can post in the new company, but the sub ledger does not match the general ledger there. Copying ledger entries needs direct insert permission on the ledger tables, which SUPER has and the standard permission sets do not have.

### Between two environments

1. In the source environment open the kit and choose **Export to File**. The browser downloads `<code>.reprokit`. The file is anonymized unless you switch **Anonymize on Export** off on the kit card, see [Personal data](#personal-data).
2. In the target environment open **Repro Kits** and choose **Import from File**.

![Import from File in the kit list](docs/images/03-import-menu.png)

3. Repro Kit checks the file against the target environment before anything is written. Everything that differs is a warning: another Business Central version or country, apps that are missing or have another version, tables and fields that do not exist here or have another type, a file that is not anonymized, an anonymized file in which a keep rule left real values. The affected parts are skipped and counted. Only a kit code that is already in use with a company blocks the import.

![The import check of a file that is not anonymized and comes from another version of Repro Kit. The import goes on after OK](docs/images/04-import-check.png)

A blocking row stops the import. Here the kit code is already used by a company, and the user lacks the permission to create companies:

![The import check with two blocking rows](docs/images/13-import-check-blocked.png)

4. After you confirm, a new company `REPRO-<code>` is created and the records are imported table by table.

![The progress dialog](docs/images/05-import-progress.png)

![The register after the import](docs/images/06-imported.png)

5. Open the company. The data is there, and the document behaves like in the source, here a sales order with the customer statistics. The customer name is a replacement because the file was anonymized, and the balance is there because the kit included the open entries.

![The imported sales order in the new company, with a replaced customer name and the balance of the customer](docs/images/07-new-company.png)

An imported kit has no data in the environment itself, only in the file. Collect, export and create company are therefore switched off for it. To get a new company, import the file again.

### What the kit file contains

A zip file with `manifest.json` and one JSON file per table. The manifest records the Business Central version, the country, the installed apps with versions, the root record, whether the file is anonymized, the entry packs and, per table, the fields, the replaced fields, the fields a keep rule left as they are and the number of records. BLOB fields are stored as Base64. Media and record ID fields are not exported. An anonymized file leaves out the description of the kit, the root filter and the user who created it, and names the source company by its replacement.

## Known limits

- Records that another app rejects on insert are not imported. The number is shown per table in the kit table lines, with the first error text in **Skip Reason**. Example: the table `Expense` of the Expense Management app refuses expenses whose report is already released.
- Tables that cannot be read are skipped, for example without read permission, or tables of an app whose session stops when the table is opened. The kit lists them with the reason Skipped, their data is missing in the kit.
- A child table is only searched when the relation field is the first field of a key. Other child tables are not scanned and are logged as skipped.
- Not copied: users, permissions, secrets in isolated storage, tables without company scope, media.
- Ledgers are only copied through the two entry packs. G/L entries, VAT entries, bank entries, registers, posted documents, reservation and item tracking entries are never copied. With a pack the sub ledger does not match the general ledger, cost adjustment and posting inventory cost to G/L are not meaningful, and statistics beyond quantity, cost, balance and open items are wrong.
- An item, customer or vendor only gets entries when the kit uses it. When the document lines are a small table and the items are not, the items of the lines are not in the kit and get no entries.
- The entries of a pack are not starting points for the relation rule. A location, variant or currency that only an entry points to is in the kit when its table is small, otherwise it is missing in the new company.
- Apps missing in the target lose their tables, fields and logic. The import check lists them. If the error depends on such an app, install it in the target first.
- A kit is deliberately partial and inserted without triggers. Reports and totals are not meaningful in a repro company.
- Anonymization only covers the kit file and only the fields it recognizes, see [Personal data](#personal-data). Setups with live addresses (interfaces, mail) are copied as they are, nothing is neutralized yet.

The full list is in [docs/concept.md](docs/concept.md).

## Personal data

A kit contains real records. When the kit file is written, personal data is replaced, unless you switch **Anonymize on Export** off on the kit card.

**What is replaced:** names, street addresses, e-mail addresses, phone and fax numbers, bank account numbers and IBANs, registration and other identity numbers, user names. The fields are recognized by their name, so tables of other apps are covered as well. The same value gets the same replacement in every table of the file: a customer name on the customer, on the order and on a ledger entry is still the same text, so the records fit together. The replacement cannot be traced back, and the next file uses other replacements. Length and shape stay (an IBAN keeps its country and its length, a phone or identity number keeps its digits as digits and its letters as letters, an e-mail address ends with `@example.com`), because errors often depend on them. A user name is the exception: its replacement has 17 characters, however long the name is (less only in a field that is shorter than that).

**User names** are the one case where a key changes. A field counts as a user name when it points to the user table or to a field that holds a user name, or when its name says so ("User ID"). The user id on a ledger entry, the key of the user setup and every field that points to that key get the same replacement, so the user setup of a document is still found in the new company. Because these fields only fit together when all of them are replaced, a keep rule is not possible for a user name in a key or in a reference to one. A field with less than 17 characters is filled with a shorter replacement without the mark `ANON-`. When a key and a field that points to it have different lengths and one of them is shorter than 17 characters, the two get different replacements. The standard fields for user names have 50 characters.

**BLOB fields are left empty.** Their content cannot be checked, and a note or a work description can hold anything. When the error depends on a BLOB, keep it with a rule.

**What is not replaced:**

- Numbers and codes that identify a record: customer number, vendor number, document number.
- Post code, city, county and country. Tax and shipping logic can depend on them.
- Free text in text fields: descriptions and comments. A company name inside a description stays. The descriptions of customer, vendor and G/L entries are replaced, because they usually carry the name of the customer or vendor.
- The code of the kit. The description of the kit and its root filter are left out of an anonymized file, the name of the source company is replaced.
- The names and publishers of the installed apps and the names of the tables and fields. The name of an app that was made for one company can tell whose data it is.
- Names in fields the rules do not recognize, for example a plain "Name" in a table that has no address, e-mail, phone or bank field, or a field whose name does not say what it holds. The rules read English field names.
- Dates, amounts, quantities and everything else that is not text.
- A company created with **Create Company** in the same environment. It is an exact copy, the data does not leave the environment.

**Check before you send.** The action **Personal Fields** on the kit card lists the fields that are replaced in the tables of the kit. **Show All Fields** shows the other text fields. **Replace** adds a field that was missed, **Keep** leaves the real values of a field in the file when the error depends on them. Both decisions hold for all kits of the environment, also for kits of other users. A file with kept fields still says anonymized, so the kept fields are not hidden: the export tells you how many there are, the manifest names them per table, and the import check in the target environment warns about them. Changing the rules needs the permission set **Repro Kit**. With **Repro Kit - Collect** the page shows the rules with the two actions disabled.

![The page Repro Kit Personal Fields with the fields that are replaced](docs/images/10-personal-fields.png)

Beyond that:

- Small tables are taken completely. A kit for one sales order can contain all employees and bank accounts, and in a small company all customers, vendors and contacts as well. Anonymized or not, this is business data of the source environment.
- A test or QA environment is not harmless by itself. If it was copied from production, it holds the same personal data as production.
- Only take a kit out of an environment when the owner of the data allows it. If you work for a customer, your contract has to cover copying the data to your machine.
- Send and store the file with care. Delete the file and the repro company when the error is found.
- The import check warns when a file is not anonymized or keeps real values in single fields, and the kit list shows it.
- The safest source is still an environment with demo data or a sandbox that was anonymized first, for example with the [Record-Deletion-Tool](https://github.com/wbrakowski/Record-Deletion-Tool).

The anonymization lowers the risk, it does not make a file safe to publish. This section is a hint from a developer, not legal advice.

## Reporting a problem

Open an [issue](https://github.com/wbrakowski/Repro-Kit/issues/new/choose) and pick the bug report or the feature request. For a bug it helps to know the version of Repro Kit and of Business Central, the step that failed (collect, create company, export, import, delete) and the lines of **Show Log**. Do not attach a kit file or real data to an issue, not even an anonymized one, see [Personal data](#personal-data).

## Planned features

- List of differences after import, for example entries that were not copied
- Neutralize rules for interfaces and mail setup, user mapping
- Rules as data: include a table completely, exclude a table, further entry packs, anonymization rules as a file

## Technical details

- Business Central 29.0 or later, target Cloud (also runs on-premises)
- Object ID range 98500 to 98599, tests 98600 to 98649
- Namespace `ReproKit`
- No dependencies besides the Microsoft base application
- Tested in the web client with Business Central 29.1 containers (German), including an environment with many third-party apps
- Collecting starts background sessions (`StartSession`), which needs a Business Central environment that allows them. In a test run, sessions are not possible: the test app switches to the calling session through the event `OnBeforeCollect`.

## Repository layout

- `Waldemar Brakowski_Repro Kit_0.3.0.0.app`: the compiled app
- `app/`: the extension
- `test/`: automated tests (AL Test Toolkit)
- `docs/`: concept, the screenshots used here and `history/` with the work orders of the first three steps

Open `Repro-Kit.code-workspace` in VS Code to work on both projects.

## Related tools

- [Record-Deletion-Tool](https://github.com/wbrakowski/Record-Deletion-Tool): bulk deletion, backups and anonymization for sandboxes
