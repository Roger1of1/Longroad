# Wellness export CSV: column contract

The `csv` member of a wellness export ([wellness-export.schema.json](wellness-export.schema.json)) is a daily table, written by
`ExportCSV.text` (Sources/Insights/Export) from `WellnessExportBuilder.csvRows`. It travels only inside the encrypted file; the
app never writes it to disk on its own. `WellnessExportSchemaTests` (InsightsTests, Linux and Mac) reads the column table below
and checks it against `MetricID` and `MetricStyleCatalog`, and checks the builder's output against the rules.

## Rules

- **Encoding.** UTF-8 text, comma-separated, every line ending in LF (`\n`, which RFC 4180 readers accept), the last one
  included. No cell is quoted: no cell can contain a comma, a quote or a line break.
- **Header.** The first line names the columns: `date`, then one column per exported metric, in the order of the table below.
  A column is left out when the export leaves its metric out: `bodyAge` for a doctor, and for any audience when the person
  turned body age off. No other column is ever left out.
- **Rows.** One line per local day of the export's window (`days`, at most 400 days), oldest first, with no gap: a day without
  any value is still a line.
- **Date.** `YYYY-MM-DD`, the local calendar day in the cycle's own time zone (a night belongs to the day it ends on).
- **Values.** In the metric's storage unit (the unit column; a reader converts for display), rounded to 4 decimals with
  trailing zeros and the point removed (`ExportCSV.number`: `50`, `7.5`, `1.2346`), independent of the device's locale; `-0`
  is written `0`. HRV goes through a log round trip in the series, which is why 4 decimals are kept (50 ms comes back as
  49.99999999999999, written `50`).
- **Missing values.** An empty cell. Nothing is filled in, interpolated or adjusted: a day without a reading, a non-finite
  value and a watch VO2 max sample taken in heat (excluded as an outlier) are all empty.
- **Cadence.** A nightly metric has at most one value per night, a daily one per day; a weekly metric has a value on the
  day its week's value is dated and empty cells between; a sparse one only on the days it was measured.

## Columns

| Column | Unit (`MetricUnit`) | Cadence | Value |
|---|---|---|---|
| `date` | – | – | The local day, `YYYY-MM-DD` |
| `hrv` | `milliseconds` | `nightly` | Overnight heart rate variability |
| `sleepingHeartRate` | `beatsPerMinute` | `nightly` | Resting heart rate during sleep |
| `respiratoryRate` | `breathsPerMinute` | `nightly` | Respiratory rate during sleep |
| `skinTemperature` | `degreesCelsiusDelta` | `nightly` | Skin or wrist temperature as a deviation from the personal baseline |
| `bloodOxygen` | `percent` | `nightly` | Blood oxygen saturation during sleep |
| `sleepDuration` | `hours` | `nightly` | Time asleep |
| `sleepRegularity` | `sriPoints` | `weekly` | Sleep Regularity Index of the week |
| `bedtime` | `minuteOfDay` | `nightly` | Sleep onset as minutes after local midnight, a circular quantity (0 to 1440) |
| `steps` | `steps` | `daily` | Steps |
| `activityEquivalents` | `stepEquivalents` | `daily` | Activity in step equivalents |
| `cardioFitness` | `mlPerKgPerMin` | `sparse` | The watch's VO2 max estimate (read for its direction only) |
| `walkingSpeed` | `metersPerSecond` | `daily` | Walking speed (iPhone) |
| `walkingHeartRate` | `beatsPerMinute` | `daily` | Heart rate while walking |
| `heartRateRecovery` | `beatsPerMinute` | `sparse` | Heart rate recovery after exercise |
| `daytimeRestingHeartRate` | `beatsPerMinute` | `daily` | Daytime heart rate at rest |
| `bodyAge` | `years` | `weekly` | Body age, as an offset from calendar age |

Changing the table (a column added, renamed or moved, a unit changed) changes the export's format: see
[README.md](README.md#changing-a-format).
