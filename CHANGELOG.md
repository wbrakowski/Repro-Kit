# Changelog

## Unreleased

- Step 1: register of kits, collector (size rule, relation rule, dimension sets), preview per table, copy into a new `REPRO-` company, delete with checks, delete expired companies.
- Permission sets `Repro Kit` and `Repro Kit - Collect`.
- Action "Choose Record" on the kit card: pick the root record from the list page of the root table.
- Test app with 22 tests for the collector, the company handling and the card.
- Step 2: kit file. Action "Export to File" (list and card) writes a `.reprokit` zip with a manifest and one JSON file per table. Action "Import from File" (list) checks the file against the environment (blocking and warning lines), creates a new company and imports the records.
- Origin and source environment in the register. The first write error of a table is kept in "Skip Reason".
- 13 more tests (value converter, exporter, importer).
