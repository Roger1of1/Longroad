# WHOOP `journal_entries.csv`: the columns Longroad reads

Not a format Longroad writes: it is the Journal file of WHOOP's own data export, which Settings > Data > Import WHOOP Journal
imports in the builds with WHOOP (Debug and Internal; the public build has no such row) (specification 11.7; `JournalEntriesCSV.parse` in Sources/AppCore/DataRights). Each answer it maps becomes a journal tag, stored in the
`JournalTag` table and carried by every backup as `journalTags` ([backup-envelope.schema.json](backup-envelope.schema.json)).
WHOOP owns the file; this page records what the parser relies on. **The column names are the community's recollection of the
export, not yet checked against a real file** (`docs/field-validation.md`, item 7); when that check is done, only `Column` and
the time formats change. `ExportFormatContractTests` (AppCoreTests, Mac) checks the table and the example below against the
parser.

## Rules

- **CSV.** RFC 4180: a quoted field may hold commas and line breaks, `""` is one quote; `\r\n` and `\n` both end a record;
  blank lines are skipped; a byte-order mark before the first column name is ignored.
- **Header.** Columns are found by name (surrounding spaces trimmed), in any order; columns not listed are ignored; when a name
  appears twice the first one counts. A file without one of the required columns is refused as a whole
  (`JournalCSVError.missingColumns`), and an empty file too (`JournalCSVError.empty`).
- **Questions.** Only five questions are imported, recognized by keywords, ignoring case (`JournalQuestion.classify`):
  `vaccin` (vaccine), `caffeine` with `late` (late caffeine), `alcohol`, `travel`, and `sick` or `ill` (sick). Other rows are
  counted as skipped (unmapped). The question's text is stored verbatim.
- **Times.** `yyyy-MM-dd HH:mm:ss`, also with `T` for the space and with fractional seconds, local to the row's `Cycle
  timezone`; a time with its own offset (`Z`, `+08:00`) uses that offset instead. An empty `Cycle end time` (a cycle in
  progress) is stored as the start.
- **Time zone.** `UTC±HH:MM`, `±HH:MM`, `±HHMM`, `±HH`, `UTC`, `GMT` or `Z`; at most 14 hours.
- **Answer.** `true`, `yes` or `1` for yes; `false`, `no` or `0` for no; ignoring case.
- **Bad rows.** A row whose start time, end time or answer cannot be read is counted as skipped (malformed); the rest still
  import. Rows merge into the store by (cycle start, question), so importing the same file twice changes nothing.

## Columns

| Column | Required | Becomes |
|---|---|---|
| `Cycle start time` | yes | `cycleStart` |
| `Cycle end time` | yes (may be empty) | `cycleEnd` |
| `Cycle timezone` | yes | the offset for both times |
| `Question text` | yes | `question` |
| `Answered yes` | yes | `answeredYes` |
| `Notes` | no | `notes` (empty when the column or the cell is missing) |

## Example

This file imports two tags (alcohol and travel) and skips one unmapped row:

```csv
Cycle start time,Cycle end time,Cycle timezone,Question text,Answered yes,Notes
2026-10-30 23:10:00,2026-10-31 22:45:00,UTC+08:00,Have any alcoholic drinks?,true,"two glasses, with dinner"
2026-10-30 23:10:00,2026-10-31 22:45:00,UTC+08:00,Did you travel today?,no,
2026-10-30 23:10:00,2026-10-31 22:45:00,UTC+08:00,Read before bed?,yes,
```
