# Repro Kit for Business Central

Reproduce a scenario from one Business Central environment in another one.

You pick a record, for example a sales order that behaves strangely. Repro Kit collects that record together with everything it needs to behave the same way (lines, customer, items, setup, posting groups, number series, dimensions) and puts it into a **new, separate company**. When you are done, Repro Kit deletes that company again. Existing companies are never changed.

**Status:** early development, not usable yet. See [docs/concept.md](docs/concept.md) for the design and [docs/step-1.md](docs/step-1.md) for the first deliverable.

**Important:** for illustration purposes only, without warranty. Use at your own risk.

## Planned features

- Collect a record with its references, its detail records and all small tables (setup and master data)
- Preview of what will be copied, with the reason for every table
- Copy into a new company in the same environment, or export to a file and import in another environment
- Check before import: Business Central version, installed apps, missing tables and fields
- List of differences after import, for example inventory that was not copied
- Delete only companies that Repro Kit created itself

## Technical details

- Business Central 29.0 or later, target Cloud (also runs on-premises)
- Object ID range 98500 to 98599, tests 98600 to 98649
- Namespace `ReproKit`
- No dependencies besides the Microsoft base application

## Repository layout

- `app/`: the extension
- `test/`: automated tests (AL Test Toolkit)
- `docs/`: concept and work orders

Open `Repro-Kit.code-workspace` in VS Code to work on both projects.

## Related tools

- [Record-Deletion-Tool](https://github.com/wbrakowski/Record-Deletion-Tool): bulk deletion, backups and anonymization for sandboxes
