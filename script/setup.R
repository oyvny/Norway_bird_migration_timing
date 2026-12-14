# Restore the package versions recorded for the verified analysis.
# Run once from the repository root: Rscript --vanilla script/setup.R
if (!requireNamespace("renv", quietly = TRUE)) {
  install.packages("renv", repos = "https://cloud.r-project.org")
}
# Use the dated snapshot so pinned Windows binaries remain available.
Sys.setenv(RENV_CONFIG_REPOS_OVERRIDE = "https://packagemanager.posit.co/cran/2026-12-04")
renv::restore(project = ".", library = "R_library", lockfile = "renv.lock", prompt = FALSE)
