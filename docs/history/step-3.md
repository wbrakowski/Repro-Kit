# Step 3: Anonymization on Export and Entry Packs

> Historical work order, kept as a record of how the app was built. It is not updated. The current state is in [README.md](../../README.md) and [concept.md](../concept.md).

Read `concept.md`, `step-2.md` and `.github/copilot-instructions.md` first. This step adds two independent features. Part A lets a kit file leave an environment without real personal data. Part B copies selected ledger entries so that errors that need inventory or balances can be reproduced. Findings, neutralizing, user mapping and the rule file stay out (steps 4 and 5).

Free object ids: app 98537 to 98599, test app 98619 and 98621 to 98649. Ids continue at 98537 and 98621.

## Decisions to Confirm

Proposed answers to the open questions. The parts below are written on this basis.

| No. | Question | Proposal | Reason |
|---|---|---|---|
| 1 | How are personal fields recognized? | By field name pattern and field type, for every table in the kit, plus the data classification the customer maintains, plus rules per field. No table list. | Works for tables of apps this repository does not know. |
| 2 | Export only or also Create Company? | Export only. Create Company stays an exact copy. | A company in the same environment does not move data anywhere. An exact copy is the better repro. |
| 3 | Default or option? | Field "Anonymize on Export" on the kit, switched on for new kits. Switching it off needs a confirmation in the page. | The safe way is the default, the exact way stays possible. |
| 4 | What if the error depends on the real values? | Equality, emptiness and length survive. Single fields can be kept by rule. The file and the importing side show what was replaced. See "When the Error Depends on Real Values". | The user can narrow it down without giving up anonymization for the whole kit. |
| 5 | Post code, city, county, country | Stay. Only the street lines are replaced. | They carry a table relation, tax and shipping logic depends on them, and without name and street they do not identify a person. |
| 6 | User ids | Stay in this step, named as a limit. They are handled together with the user mapping in step 4. **Changed in version 0.2.1.0:** user names are replaced, also in keys and in the fields that point to them, the same way everywhere. Only the mapping to the test user stays in step 4. | They sit in primary keys and relation fields. Replacing them only pays off once the reporting user is mapped to the test user. The review of 0.2.0.0 judged a real user name in every ledger entry as too much for a file that says anonymized. |
| 7 | Which packs first? | "Inventory" (items) and "Open Entries" (customers and vendors). Both off by default. | These two cover availability, costing, balance and application errors. |
| 8 | How does a part of a ledger stay consistent? | Inventory: complete history of an item or nothing. Open entries: open entries with all their detailed entries. | See "Consistency". |
| 9 | Version | 0.2.0.0, format version of the file stays 1 (only new optional properties). | A file from 0.2.0.0 can still be imported with 0.1.0.0. |

## Verify First (short spike, no feature code)

Record the results in `concept.md` under "Verified Platform Facts".

1. `Data Sensitivity` (the table behind the Data Classification Worksheet) can be read with the Cloud target, filtered on company, table and field. If not, that source is dropped.
2. `Insert(false, true)` into `Item Ledger Entry`, `Value Entry`, `Cust. Ledger Entry` and their detail tables of the new company: works with SUPER? Which permission does a normal user need? The app does not elevate. Tables that cannot be written are listed as failed, as today.
3. After a copy with entry packs: post a sales order in the repro company. New entries must get numbers behind the copied ones.

Result (Business Central 29.1 sandbox container, German version, throwaway app with the Cloud target):

1. `Data Sensitivity` has the scope OnPrem (compiler error AL0296). The data classification cannot be read, this source is dropped.
2. With SUPER, `Insert(false, true)` into a new company works for `G/L Entry`, `Cust. Ledger Entry`, `Detailed Cust. Ledg. Entry`, `Vendor Ledger Entry`, `Detailed Vendor Ledg. Entry`, `Item Ledger Entry`, `Item Application Entry` and `Value Entry` (50 of 50 records each, `Warehouse Entry` is empty in the demo company). The permission sets of the base application only grant indirect insert on these tables. A user without SUPER and without a permission set of their own with direct insert gets these tables listed as failed. Not tested with such a user.
3. Item ledger, value, item application and warehouse entries take their number from a number sequence per company. The sequence is created on first use from the highest entry number in the table and is moved forward when it is behind the table (`Sequence No. Mgt.`). After copying the 50 highest entries, a session in the new company got last + 1 for each of these tables. Customer and vendor ledger entries are different: they take the number of the next G/L entry (last G/L entry + 1). Without G/L entries the counter starts at 1 and can run into a copied entry. The open entries pack therefore also takes the G/L entry with the highest number, see part B.

## Part A: Anonymization on Export

### Scope

- Applies when the file is written. The source data is never changed (collecting stays read-only) and real values of replaced fields never reach the file.
- Create Company in the same environment is not affected. A repro company created from an anonymized file contains the replaced values.
- The manifest of an anonymized file has no `createdBy`. The source company name stays, it is needed to tell kits apart. Since version 0.2.1.0 the description and the root filter are left out as well, and the source company name is replaced like a name in the tables.

### Which Fields

Candidates: fields of class Normal with type Text or Code that are not part of the primary key and have no table relation. This keeps every reference between records intact without any knowledge about the tables.

A candidate is replaced when one of these holds:

1. **Name pattern.** The English field name from the table `Field` is compared without regard to case, blanks and punctuation, so affixes of other apps do not matter (`E-Mail`, `Email 2`, `ABC E-MailXYZ`).

   | Category | Field name contains | Replacement |
   |---|---|---|
   | E-mail | email | E-mail |
   | Phone | phone, fax, mobile, telex | Digits |
   | Bank | iban, bank account no, bank branch no, giro | Digits |
   | Identity number | vat registration no, social security no, tax id | Digits |
   | Address | address (unless already e-mail) | Text |
| Name | name, contact, representative | Text, but only in a **person table** or with a **party word** |

   A person table is a table that has at least one candidate of the categories e-mail, phone, bank or address (customer, vendor, contact, employee, salesperson, location, company information, document headers, and the same kind of table in any other app). Party words are customer, vendor, contact, employee, person, bill-to, sell-to, ship-to, pay-to, buy-from. So `Name` of a customer and `Customer Name` of a ledger entry are replaced, `Name` of a G/L account or a dimension value is not.
2. **Data classification.** The field is classified as Personal or Sensitive in `Data Sensitivity` for the current company (if verified, see above). Replacement Text.
3. **Rule.** A rule with the action Replace exists for the field. Built-in rules for standard tables: `Description` of `Cust. Ledger Entry` and `Vendor Ledger Entry` (payment lines usually carry the name), since version 0.2.1.0 also `Description` of `G/L Entry`.

A rule with the action Keep wins over everything.

### Replacement

- One secret random value per export, kept in memory only. Replacement = derived from SHA-256 of secret plus upper-case original (`Cryptography Management` of the system application, no new dependency). Same original, same replacement, in every table of the file. Two exports of the same data give different replacements and cannot be joined.
- **Text**: `ANON-` followed by hash characters, cut or repeated to exactly the length of the original (hash characters only when the original is shorter than 9 characters).
- **E-mail**: hash characters plus `@example.com`, cut to the field length.
- **Digits**: every digit is replaced by another digit, all other characters and the length stay (`+49 30 1234-56` keeps its shape, an IBAN keeps its country letters). Since version 0.2.1.0 the letters of phone and identity numbers are replaced by other letters, bank data keeps its letters.
- **User names** (since version 0.2.1.0): `ANON-` and 12 characters of the hash, whatever the length of the name is. Fields with less than 17 characters get the hash without the prefix. BLOB fields are left empty.
- Empty stays empty.

### When the Error Depends on Real Values

- Preserved: which values are equal, which are empty, the length, and for phone, bank and identity numbers the shape. Errors about string length, missing values and duplicates behave the same.
- Lost: sort order and search by name, special characters and blanks inside names, check digits (a replaced IBAN or VAT registration number is not valid), meaning of free text.
- The page "Repro Kit Personal Fields" shows before the export which fields of the kit will be replaced and why. There the user sets a single field to Keep (or adds a field with Replace). The decision is stored as a rule for the environment.
- The last resort is "Anonymize on Export" off for this kit, with a confirmation.
- The manifest stores `anonymized` and the replaced field numbers per table. The import check shows a warning line when a file is not anonymized, the register of the importing side shows "Anonymized".
- README, section "Personal data": recommended order (export anonymized, import, check that the error still shows, otherwise keep the suspicious field and export again) and the list of what is not replaced.

### Not Replaced (must be shown in the README)

Primary key values and relation fields (numbers, codes, user ids), post code and city, free text (descriptions, comments), BLOB contents, dates such as a birth date, amounts. Anonymization lowers the risk, it does not make a kit free of personal data by guarantee.

Changed in version 0.2.1.0: user names are replaced, also in primary keys and relation fields, and BLOB fields are left empty unless a rule keeps them. The README section "Personal data" has the current list.

### Objects (app)

- Enum `Repro Kit Field Category` (E-Mail, Phone, Bank, Identity Number, Address, Name, Classified, Rule) and enum `Repro Kit Field Action` (Replace, Keep).
- Table `Repro Kit Field Rule` (Table No., Field No., Action, captions as FlowFields). Not company-specific data of a kit: rules hold for the environment. File import and export of rules is step 5.
- Table `Repro Kit Personal Field` (temporary use only: Table No., Field No., names, Category, Action) and page `Repro Kit Personal Fields` (list for one kit, actions Keep and Replace, action to add a field).
- Codeunit `Repro Kit Field Classifier`: decides per table which fields are replaced and with which category. No database access per record, the result per table is cached.
- Codeunit `Repro Kit Anonymizer`: secret per run, the three replacements.
- Changes: `Repro Kit` gets "Anonymize on Export" (Boolean, InitValue true) and "Anonymized" (Boolean, filled on import). `Repro Kit Exporter` passes every value of a replaced field through the anonymizer and writes the new manifest properties. `Repro Kit Importer` and `Repro Kit Compatibility` read them. Card and list show the new fields, the card gets the action "Personal Fields". Permission sets get the new objects.

### Tests (test app, own tables only)

New test tables: a person table (name, address, e-mail, phone, IBAN, city with relation, a field with an affix, a BLOB), a document table that repeats name and e-mail, a table with `Name` but without any person field.

- Classifier: every category is found, the field with affix is found, primary key and relation fields never, `Name` without person field is not, `Customer Name` in a table without person field is.
- Replacement: same value gives the same result in two tables, values that differ only in case as well, different values differ, empty stays empty, length is kept, e-mail ends with `@example.com`, digits keep the shape.
- Export: the table files of an anonymized kit do not contain any of the original values (search the file text), the manifest lists the replaced fields and has no `createdBy`. With the option off the originals are in the file.
- Rules: Keep leaves the value, Replace adds a field, Keep wins over a pattern.
- Round trip: export anonymized, import into a `REPRO-TEST` company, references between the test tables still resolve, "Anonymized" is set. `AutoCommit`, cleanup as in step 2.
- Two exports of the same kit give different replacements.

## Part B: Entry Packs

### Packs

A pack is switched on per kit ("Include Inventory", "Include Open Entries", both off by default) and is part of the collection, so it applies to the preview, to Create Company and to the export.

| Pack | Anchor | Tables | Which records |
|---|---|---|---|
| Inventory | Item | `Item Ledger Entry`, `Value Entry`, `Warehouse Entry` (through "Item No."), `Item Application Entry` (through "Item Ledger Entry No.") | The complete history of the item. |
| Open Entries | Customer | `Cust. Ledger Entry` with Open = true (through "Customer No."), `Detailed Cust. Ledg. Entry` (through "Cust. Ledger Entry No.") | Open entries and all their detailed entries. |
| Open Entries | Vendor | `Vendor Ledger Entry` with Open = true, `Detailed Vendor Ledg. Entry` | The same. |

**Anchors** are the records of the anchor table that the kit uses: taken as root, reference or detail, or referenced by such a record while the anchor table is a small table. Items, customers and vendors that are in the kit only because their table is small get no entries. Otherwise a demo company would bring its whole ledger.

Records of a pack get the new reason "Entry Pack". They are not starting points for the relation rule.

### Consistency

- **Inventory: all or nothing per item.** Quantity on hand is the sum of all item ledger entries, the cost of an outbound entry comes from the value entries of the entries it is applied to. A part of the history would show a wrong quantity or a wrong unit cost. Application entries only connect entries of the same item, so one item is complete without any other item. Warehouse entries belong to the pack because a location with bins checks the bin quantity on posting.
- **Open entries: the closed ones are not needed.** The balance is the sum of the detailed entries, and the detailed entries of a closed entry add up to zero. Open entries with all their detailed entries give the same balance, the same remaining amounts and the same due dates as the source.
- Entry numbers stay as they are. The company is new, so nothing collides.

### Limits

- At most 10,000 records per anchor record and table. An anchor above that gets nothing from the pack and is named in the note of the table line. Nothing is cut in the middle of an anchor.
- The kit limit of 100,000 records still holds. When it is reached, the remaining anchors get nothing and the table lines are marked as truncated.
- Not copied: G/L entries, VAT entries, bank account ledger entries, registers, posted documents, reservation entries. The sub ledger does not match the general ledger, cost adjustment and posting inventory cost to G/L are not meaningful, an application cannot be undone when the other entry is closed. Customer and vendor statistics beyond balance and open items are wrong.
- Entries point to documents, customers and source numbers that are not in the kit.
- Writing ledger tables needs the permission found in "Verify First". Without it the tables are listed as failed.
- With anonymization on, names in the entry tables are replaced by the rules of part A.

### Objects (app)

- Enum `Repro Kit Entry Pack` (Inventory, Open Entries). New value "Entry Pack" in `Repro Kit Reason`.
- Table `Repro Kit Pack Table` (temporary use only): Pack, Table No., Anchor Table No., Link Field No., Parent Table No. (empty when linked to the anchor), Open Field No. The engine only knows these definitions, the standard tables above are filled in as data by one procedure. Customer-specific packs never go into this repository, the rule file of step 5 will add them.
- Codeunit `Repro Kit Entry Packs`: gets the anchors and the switched-on packs from the collector, counts per anchor (read uncommitted), applies the limits and returns the records. Tables the user cannot read are listed as skipped.
- Changes: `Repro Kit` gets the two Boolean fields. `Repro Kit Collector` remembers referenced anchor records, calls the packs after the relation rule and logs the step. Card: group "Entries" with the two fields. Copier, exporter and importer need no change beyond the new reason.

### Tests (test app, own tables only)

The test app registers its own pack definitions (internal procedure, `internalsVisibleTo` exists): anchor `Repro Test Item`, entry table `Repro Test Entry` (new fields "Item No.", Open, Quantity), new detail table for the entries.

- Pack off: no entry is taken (as today).
- Pack on: all entries and details of a used item are taken, none of an item that is only in the kit through the size rule. Once with the anchor table as small table and once above the small table limit.
- Open filter: only open entries and only their details.
- Anchor above the limit: nothing taken for it, note set, the other anchor complete.
- Kit limit reached: whole anchors only, line truncated.
- Create Company and export with import: the entries arrive with the same entry numbers and `SystemId`.
- The definitions for the standard tables point to existing tables and fields (metadata check only, no business data).

## File Format

Format version stays `1`. New optional manifest properties: `anonymized`, `anonymizedFields` per table, `entryPacks`, since version 0.2.1.0 also `keptFields` per table (fields a keep rule left with their real values). Version 0.1.0.0 ignores them. A file without `anonymized` counts as not anonymized.

## Manual Check at the End

In the demo company: one sales order with an item on stock and a customer with open invoices, both packs on.

1. Create Company: inventory of the item and balance of the customer equal the source, the order can be posted, the new entries get free numbers.
2. Export anonymized into the second container and import: no real name, address, e-mail, phone number or bank account in customer, contact, vendor, employee, bank account, company information and the order. The order still opens and posts.
3. Look through the page "Repro Kit Personal Fields" for the full kit and note fields that are hit wrongly or missed. Adjust the patterns once, then add the rest to `concept.md` ("Known Limits").

## Delivery

One pull request each, merge commit, branch deleted: (1) this work order and the new step order in `concept.md`, (2) anonymization, (3) entry packs, (4) release 0.2.0.0 with CHANGELOG (version and date), versions in `app/app.json` and `test/app.json`, new `.app` in the repository root, README sections "Personal data", "Known limits" and "Planned features".

## Deviations from this Work Order

Anonymization

- The data classification is not used (see "Verify First"). The category Classified does not exist.
- A relation to a field outside the primary key is not a reference. The sales header points with "Sell-to Customer Name" to the name of the customer, not to its number. Such a field is treated like any other text field, and because both sides get the same replacement the link still holds.
- An identity number also makes a table a person table. Registration numbers count as identity numbers ("Registration No.", "Registration Number"), "user" counts as a party word.
- Names that contain a technical word (file name, folder, workspace, package, layout, template) are never replaced.
- A value in an e-mail field that has no `@` is replaced like a text.
- The page has no action to add a field. "Show All Fields" lists every field that could be replaced, and Replace works on any of them. Replace on a field that is replaced anyway and Keep on a field that stays anyway store no rule.
- An upgrade codeunit switches "Anonymize on Export" on for kits that exist before version 0.2.0.0. Without it they would export real data. Since version 0.2.1.0 an upgrade tag guards the step, and an install codeunit sets the tag on a new installation.
- Checked with a kit for one sales order of the demo company (444 tables, 18,747 records): 75 real names, addresses, e-mail addresses and phone numbers of customers, vendors, contacts, employees, salespeople and the company were searched in the file. What was still found: company names in free text (descriptions of posted lines and expenses, transaction texts of bank statements), in a field without a name word (the organization of a participant) and in the name field of tables that have no address, e-mail, phone, bank or identity field (manufacturers, accounts), and one name that is also a city. No name of a person, no address, no e-mail address and no phone number was left.

Entry packs

- The open entries pack also takes the G/L entry with the highest number (one record). Customer and vendor ledger entries get the number of the next G/L entry (see "Verify First"). Without a G/L entry the new company would start at 1 and a new invoice could ask for the number of a copied entry. `Repro Kit Pack Table` has the field "Last Record Only" for this. The record is only taken when the pack took at least one entry.
- A record of a small anchor table is also used when a detail in a small table points to it. In a small company the sales lines are a small table: they are in the kit, but nobody follows their references, so the items of the order would not be known. The collector therefore reads the details of every record it processes when the detail table is small and notes the records they point to. This goes one level deep. A record noted this way only gets entries when it is in the kit.
- A pack with a table the user cannot read is left out as a whole and the table is listed as skipped. A part of a pack would give a wrong quantity or balance.
- The test app does not call an internal procedure, it subscribes to the internal event `OnAfterGetPackTables` of `Repro Kit Entry Packs` with a manually bound subscriber. The event also lets the tests lower the two limits.
- The manifest property `entryPacks` is an object with `inventory` and `openEntries`. The import shows both values on the kit.
- The card has no groups "Entries" and "Kit File". The web client only opens the first groups of a card, so the new groups and the table list were collapsed. The four fields are in "General", the table list follows and "Company" comes last with the company name shown in its collapsed header.
- Manual check, done with a throwaway app in the demo company (order 101003, item 1920-S, customer 30000). The kit took 58 item ledger, 58 item application and 60 value entries, 6 open customer entries with 6 detailed entries and 1 G/L entry, none failed. Quantity on hand (503), cost amount (255,524.00), balance (50,559.40) and the number of open entries are the same in the copy. The order was shipped and invoiced in the copy: quantity on hand 495, cost of the shipment 8 x 508.00, new G/L entries 4385 to 4388, new customer entry 4388, new item entry 813, all numbers free. The same kit as an anonymized file, imported again: same quantity and balance, customer name and entry description replaced. The second container no longer exists, so the file was imported in the same container, as the automated test does.

## Not in This Step

Replacing user ids, anonymizing a company in the same environment, anonymizing free text and BLOB contents, G/L and bank entries, reservation and item tracking packs, further packs or rules from a file, findings, neutralizing. Do not add them early. (Replacing user ids and leaving BLOB fields empty came with version 0.2.1.0 after the review.)
