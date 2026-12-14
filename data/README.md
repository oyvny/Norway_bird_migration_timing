# Processed data and dictionary

Download the processed data from the manuscript data repository on Zenodo and extract them into this folder. The Zenodo DOI/link is pending. These files are the inputs to the publication analysis. They were derived from existing WP1 datasets and are licensed CC BY 4.0; see `../LICENSE_STATUS.md`. Raw polar volumes, full vertical profiles, the Lista observation workbook, the 40 GB seNorge NetCDF, and the original manuscripts are not required for reproduction from this archive.

## Radar inputs

`nocturnal_scans.csv.gz` contains the three study radars' nocturnal scans at ten-minute clock times. It deliberately retains all months: the original analysis selects migration seasons at later stages. It is extracted from `data/vpts100/yearly/data_allday_int_full.rds` without recalculating the pre-existing integration, night labels, or night lengths. Timestamps (`datetime`, `sunset`, and `sunrise`) are numeric Unix seconds since 1970-01-01 00:00:00 UTC, including fractional seconds. The analysis restores them as POSIXct in Europe/Oslo before night calculations and parses the date column as an R Date.

| Field | Meaning / unit |
| --- | --- |
| `radar` | `nobml`, `nohgb`, or `nohur` |
| `datetime` | Scan time as Unix seconds; restored to POSIXct in Europe/Oslo by the analysis |
| `mtr` | Integrated migration traffic rate, birds km^-1 h^-1, before this notebook's extra filtering |
| `vid` | Vertically integrated bird density, birds km^-2, before this notebook's extra filtering |
| `year` | Source calendar year |
| `date` | Source calendar date (R Date) |
| `season` | Source half-year label, `spring` or `autumn`; exact migration-season limits are applied in the script |
| `sunset`, `sunrise` | Precomputed solar-event times for the scan's calendar date |
| `migration_night` | Day-of-year index assigned to the migration night; retained as supplied, including year-boundary values |
| `night_duration` | Precomputed night duration in hours |

`profile_scan_summary.csv.gz` contains sufficient statistics calculated from altitude profiles for 362,488 of the 362,656 integrated nocturnal scans. Each input retains its own source day/night mask. At daylight-saving transitions, 168 scans labelled nocturnal in the integrated input are labelled daytime in the profile input; their missing profile joins are handled as in the source notebook. It supports the exact extra filtering/reconstruction definitions in the notebook.

| Field | Meaning / unit |
| --- | --- |
| `radar`, `datetime` | Join keys to scan input |
| `profile_year`, `profile_migration_night` | Year and night ID from the profile source, used for reconstruction-night selection |
| `n_dbz7` | Number of retained altitude bins with DBZH >=7 dBZ |
| `n_dbz2` | Number of retained altitude bins with DBZH >=2 dBZ |
| `n_reconstructed_bins` | Number of potential density-replacement bins, before night/rain selection |
| `vid_reconstructed` | Altitude-weighted VID if all candidate bins were replaced by eta/11, birds km^-2 |

The statistics first retain nocturnal scans at minutes 0, 10, ..., 50 and bins with `height > radar_height - 100`. Candidate bins require nonmissing `sd_vvp`, `sd_vvp < 2 OR is.na(dens)`, and `height <= floor(radar_height / 100) * 100 + 20 * 20`. The density replacement is `eta / 11`. Each bin has integration weight `min(max(height + 100 - integration_height, 0), 100) / 1000` km. The original code uses the first retained profile radar height at each site as this reference across all years: 102 m (`nobml`), 631 m (`nohgb`), and 350 m (`nohur`). Altitude filtering and the candidate cutoff still use each profile's own `radar_height`; at `nohur` this changes to 363 m in later years. Rain flags, initial peak-night selection, and the source's requirement of **more than one** candidate bin are applied in the analysis, not pre-applied here.

All statistics are derived from `data/vpts100/yearly/data_allday_full.rds`, the exact combined profile input read by the manuscript notebook. The compact statistics preserve the original altitude filtering and integration.

`radars_utm33.csv.gz` contains radar coordinates projected to the temperature raster's UTM 33 grid for plotting.

## Lista counts

`lista_seasonal_counts.csv.gz` contains `season`, `yday` (day of year), and `n_birds` (summed counts). It derives from Lista Bird Observatory's 1990-2024 systematic observations, retaining species represented by >100 observation records and excluding source groups `raptors` and `seabirds`. Seasonal labels split the calendar year at July, as in the original figure script. Counts are summed across years and species. Species groups and the frequency screen were applied before creating this summary.

## Temperature

`monthly_temperature.csv.gz` contains `x`, `y` (metres in the source UTM 33 projection), `temperature` (degrees Celsius), and `month` (calendar month). Each value is the mean of available daily seNorge TG values in that month during 2003-2022; December, January-May, and September-November are included. The explicit display extent is easting -75000 to 500000 m and northing 6450000 to 7050000 m. Missing cells follow the NetCDF's existing mask. This is a reproducible replacement for a missing original helper, rather than a claim of identical original map masking.

Source: Lussana, C. (2023), seNorge/TG: Daily mean temperature over Norway, <https://doi.org/10.5281/zenodo.8254455>. Retain this attribution and the archive contributors' attribution when using the derived temperature data.

## Missing data and interpretation

Compressed CSV inputs use `NA` for missing values. Scripts read the compressed files directly and explicitly restore radar date/time types; no RDS files or intermediate source inventories are required. The analysis retains the source's missing-value rules: nightly scan means use `na.rm = TRUE`, density integration sums use `na.rm = TRUE`, reconstructed integrated scans with missing VID are omitted, and diel bin means/weighted summaries preserve their original default missing-value handling. No imputation or additional quality exclusions are introduced.

`vid_nightly` in generated outputs is an activity index: mean VID multiplied by night duration, with units birds h km^-2. It is not a count of birds passing the radar. MTR remains a comparison metric; it is not substituted for VID except where the retained source ordering is explicitly documented.

## Integrity and scope

Historical raw-to-profile processing and sunrise/sunset generation were not independently rerun. The supplied files are sufficient for the statistical analysis, but they do not permit arbitrary alternative altitude cutoffs to be recalculated from this compact archive alone.
