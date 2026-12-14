finding_shortest_date_interval <- function(data = data_season,
                                           migration_prop = 0.5){
  year <- unique(data$year)
  total_migration <- sum(data$vid_nightly, na.rm = T)

  target_migration <- migration_prop * total_migration


  shortest_interval <- nrow(data)
  best_start <- NA
  best_end <- NA

  for (start_idx in 1:nrow(data)) {
    cum_sum <- 0
    for (end_idx in start_idx:nrow(data)) {
      cum_sum <- cum_sum + data$vid_nightly[end_idx]

      if (cum_sum >= target_migration) {
        interval_length <- end_idx - start_idx + 1
        if (interval_length < shortest_interval) {
          shortest_interval <- interval_length
          best_start <- start_idx
          best_end <- end_idx
        }
        break
      }
    }
  }

  start_date <- as.Date(ISOdate(year, 1, 1)) + (round(data$migration_night[best_start], 0) - 1)
  end_date <- as.Date(ISOdate(year, 1, 1)) + (round(data$migration_night[best_end], 0) - 1)

  start_end_date <- data.frame(start_date, end_date)
  colnames(start_end_date) <- c(paste0("start_shortest_continous_", migration_prop * 100, "_perc_date"), paste0("end_shortest_continous_", migration_prop * 100, "_perc_date"))

  return(start_end_date)
}
