delineate_migration_season <- function(data = mtr_nightly_summary){
  years <- unique(data$year)
  mtr_nightly_summary <- NULL
  for(current_year in years){
    mtr_nightly_summary_oneyear <- data %>% filter(year == current_year)

    mtr_nightly_summary_oneyear <- mtr_nightly_summary_oneyear %>%
      filter(
        (tolower(season) == "spring" & date >= as.Date(paste0(current_year, start_Spring)) & date < as.Date(paste0(current_year, end_Spring))) |
          (tolower(season) == "autumn" & date >= as.Date(paste0(current_year, start_Autumn)) & date < as.Date(paste0(current_year, end_Autumn)))
      )
    mtr_nightly_summary <- rbind(mtr_nightly_summary, mtr_nightly_summary_oneyear)
  }
  mtr_nightly_summary <- mtr_nightly_summary %>%
    mutate(ID = paste(radar, season, migration_night, sep = "_"))

  return(mtr_nightly_summary)
}
