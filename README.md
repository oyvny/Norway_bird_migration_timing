# Nocturnal bird migration phenology in southern Norway

Analysis code for *Spring divergence and autumn synchrony in nocturnal bird migration timing at three radar sites in southern Norway*.

The study covers southwestern (`nobml`), south-central (`nohgb`), and southeastern (`nohur`) Norway in 2020-2024, with southwestern observations starting in 2021.

## Download the data

**The code requires a separate download from the manuscript data repository https://zenodo.org/records/25011125 on Zenodo.** The data are not included in this code repository. 

Download the processed data archive and extract its contents directly into `data/`, alongside `data/README.md`. Avoid an extra nested folder. The following files are required:

| File | Used by |
| --- | --- |
| `data/nocturnal_scans.csv.gz` | Main radar analysis |
| `data/profile_scan_summary.csv.gz` | Density filtering and reconstruction |
| `data/monthly_temperature.csv.gz` | Supplementary temperature maps |
| `data/lista_seasonal_counts.csv.gz` | Supplementary Lista counts |
| `data/radars_utm33.csv.gz` | Radar locations in temperature maps |

The data archive contains exactly these five compressed CSV inputs, their data dictionary, and the data license. The scripts read the compressed files directly; do not decompress them. See [the data dictionary](data/README.md). The large original altitude-profile archive, raw polar volumes, observational workbook, and full temperature NetCDF are unnecessary for this analysis.

## Run in RStudio

Open `norway-migration-phenology.Rproj`. This sets the working directory to the repository root. Use R 4.5.0 or a compatible later release. Run these commands in the Console, in order:

```r
source("script/setup.R")
source("script/analysis.R")
source("script/supplementary_figures.R")
```

Run setup once to install the package versions recorded in `renv.lock` into `R_library/` from a dated package snapshot; installation requires internet access. The analysis scripts use direct relative paths to the downloaded files. They need no command-line arguments and can be sourced or run interactively from the project root. Keep the working directory at the project root when opening scripts.

From a terminal at the repository root, the equivalent commands are:

```sh
Rscript --vanilla script/setup.R
Rscript --vanilla script/analysis.R
Rscript --vanilla script/supplementary_figures.R
```

## Contents and outputs

- `script/analysis.R`: filtering, density reconstruction, seasonal and within-night summaries, Figures 2-5, Figure S2, and Tables S1-S8.
- `script/supplementary_figures.R`: Figure S1 temperature maps and Figure S3 Lista counts.
- `script/functions/`: supporting analysis functions.
- `data/README.md`: required inputs and variable definitions.
- `renv.lock`: tested package versions.

Generated manuscript tables, figures, annual within-night estimates, and session information are written to `outputs/`. This folder, downloaded datasets, and installed packages are ignored by Git. Figure 1 is a manuscript illustration rather than an analysis output.

## Calculation conventions

The scripts retain the implemented analysis: density reconstruction uses the original nominal 400 m cutoff and requires more than one qualifying bin; some ranked-night summaries order nights by MTR while accumulating VID; within-night curves use the scan intensities saved before additional rain filtering and reconstruction. Continuous durations use end minus start. Figure 4 retains 120-day spring and 122-day autumn denominators. Model formulas and sequential ANOVA term order are explicit in the script. The climate map uses the supplied monthly means and their existing missing-value mask. No raw radar processing is performed here.

## Licenses and citation

Code is [MIT licensed](LICENSE). The separately distributed processed datasets are CC BY 4.0; see [licenses and attribution](LICENSE_STATUS.md). Cite the associated manuscript and the released code/data versions. Add the final publication and Zenodo DOI metadata when available.
