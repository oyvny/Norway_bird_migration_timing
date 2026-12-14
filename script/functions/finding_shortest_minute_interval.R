finding_shortest_minute_interval <- function(data = data_season, migration_prop = 0.5, year  = 2023){
  radar <- unique(data$radar)
  season <- unique(data$season)
  total_migration <- sum(data$vid, na.rm = T)

  target_migration <- migration_prop * total_migration

  shortest_interval <- nrow(data)
  best_start <- NA
  best_end <- NA

  for (start_idx in 1:nrow(data)){
    cum_sum <- 0
    for (end_idx in start_idx:nrow(data)) {
      cum_sum <- cum_sum + data$vid[end_idx]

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

  start_minute <- data$time_since_sunset_round[best_start]
  end_minute <- data$time_since_sunset_round[best_end]


  start_end_minute <- data.frame(start_minute, end_minute, radar = data$radar[1], season = data$season[1], year = data$year[1], migration_night = data$migration_night[1])
  colnames(start_end_minute)[1:2] <- c(paste0("start_", migration_prop * 100),
                                       paste0("end_", migration_prop * 100))
  return(start_end_minute)
}
