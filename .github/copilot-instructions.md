# Repro Kit - Copilot Instructions

## Project Overview
Business Central AL extension (v29.0, Cloud target). It copies a record together with everything the record needs to behave the same way into a new company ("repro company"), in the same environment or through a file into another environment, and deletes that company again afterwards. Main audience: normal users working in the web client. The design, the verified platform facts and the delivery steps are in `docs/concept.md`; read it before changing anything. The work orders of steps 1 to 3 are in `docs/history/step-<n>.md` as a record.

## Public Repository: No Customer or Employer Internals
This repository is public. Nothing that belongs to a customer or to the author's employer may end up here, in any file (code, tests, comments, README, CHANGELOG, docs, these instructions, commit messages, PR texts, screenshots):
- No customer names, employer names, project names, ticket numbers or names of people.
- No names, object IDs, table or field names of customer apps or of non-public partner apps; no table lists, rules or profiles written for them. Code and tests only refer to Microsoft standard objects and to this repo's own objects.
- No customer data, not even as test data or example values. Use the test app's own tables and invented values.
- No internal paths, URLs, server, container or environment names.
- Anything customer-specific (for example rules for a customer app) lives as a file outside this repo and is imported at runtime. The repo only contains the generic mechanism.
- When a finding comes from customer work, describe it generically and leave out where it came from.

Before every commit, search the changed files for such names. If one is found, remove it and tell the user.

## Repo Layout
- `app/`: main app, id range 98500-98599, namespace `ReproKit`.
- `test/`: separate AL test app, id range 98600-98649, namespace `ReproKit.Test`, depends on `app` plus Microsoft's `Library Assert`, `Any` and `Permissions Mock`.
- `docs/`: concept, screenshots and `history/` with the work orders of steps 1 to 3.
- `app/` and `test/` are sibling folders so the AL compiler never merges them. Open both via `Repro-Kit.code-workspace`.

## Rules That Must Not Be Broken
- **Existing companies are never written to.** Data is only inserted into a company that this app created in the same run.
- **Only companies created by this app can be deleted**, after three checks: name prefix, register entry with the same company id, marker record inside the company. Never the current company.
- **No table triggers and no validation on copy**: `Insert(false, true)` so primary keys and `SystemId` stay the same.
- **Collecting is read-only** and may run anywhere. Creating and deleting a repro company is refused in a Business Central online production environment.
- **No dialogs inside the logic.** Pages confirm, codeunits do the work, so everything is testable without UI.
- **No elevated permissions**: the app works with the user's own permissions. Tables the user cannot read are skipped and listed.

## Platform Facts (verified on BC 29.1, see docs/concept.md)
- `RecordRef.Open` on system tables (>= 2000000000) fails with the Cloud target. Skip them.
- `Table Information` has scope OnPrem. Count records with `RecordRef.Count()` and `ReadIsolation(IsolationLevel::ReadUncommitted)`.
- `Table Relations Metadata` is usable with the Cloud target and exposes conditional relations, but not `where(X = field(Y))` filters.
- The `Field` table lists the system fields (numbers >= 2000000000). Exclude them by number and set `SystemId` explicitly.

## AL Conventions
- First line `namespace ReproKit;` (tests: `namespace ReproKit.Test;`), `using` statements sorted alphabetically.
- `RecordRef.ReadIsolation(...)` instead of `LockTable()`. Always check `Get()` return values. Set RunTrigger explicitly on Insert/Modify/Delete.
- Cyclomatic complexity below 8, cognitive complexity below 15: split into small helpers.
- Variable order: Record, Report, Codeunit, XmlPort, Page, Query, then RecordRef, FieldRef, Dialog, then simple types.
- Built-in methods with parentheses (`CompanyName()`, `IsEmpty()`, `Count()`).
- `ConfirmManagement.GetResponseOrDefault()` instead of `Confirm()`, and only in pages.
- ToolTips on table fields (start with "Specifies", end with a dot), not on page fields. Captions everywhere. `DataClassification` on the table.
- Every object is covered by a permission set. Promote actions with `area(Promoted)` and `actionref`.
- Labels for all user texts; locked labels end with `Tok`.

## Tests
- `Subtype = Test`, `TestPermissions = Disabled`, assertions with `Library Assert`.
- Permission sets are tested in `Repro Permission Test` with `Permissions Mock`: `SetExactPermissionSet` with the set of the app, then `Repro Test Objects` (two things that a basic permission set gives every user: execute on all objects and read on `Company`) and a set with read permission on the test tables. The execute lines of the app's sets are not tested this way. `ExcludedPermissionSets = "Repro Kit"` was tried for that and stopped taking the objects away once `Repro Kit` included `Repro Kit - Collect` (BC 29.1, cause not known). The test runner starts and stops the mock around every test. `ClearAssignments()` gives all permissions back, never call `Stop()`.
- A test that calls `Commit()` needs `[TransactionModel(TransactionModel::AutoCommit)]` and must clean up its own data.
- `asserterror` is always followed by `Assert.ExpectedError('<text>')`.
- Use the test app's own tables for data, not real business tables. The one exception is `Repro Real Entry Test`: it reads ledger entries of the company it runs in without changing them and does nothing when there are none.
- A test that creates a company uses a name with the prefix `REPRO-TEST` and removes exactly that company at the end and, as a safety net, at the start.

## After Every Change
- Update `README.md` and `CHANGELOG.md` when behavior changes.
- One pull request per change, merge commit, delete the branch.
- Significant new feature: ask the user whether the entry in the repository list "Most-Useful-BC-Repositories" should be updated and whether a blog post is wanted.
