start_end_minute_thresholds <- function(data, radars, thresholds = seq(0.25, 0.75, by = 0.05)){
  start_end_minute_full <- NULL
  for(radar in radars){
    for(season in c("Spring", "Autumn")){
      data_season <- data[data$radar == radar & data$season == season,]
      migration_nights <- unique(data_season$radar_year_migration_night_ID)
      for(threshold in thresholds){
        for(night in migration_nights){
          data_night <- data_season %>% filter(radar_year_migration_night_ID == night)
          start_end_minute <- finding_shortest_minute_interval(data = data_night, migration_prop = threshold)
          start_end_minute_full <- rbind(start_end_minute_full, start_end_minute)
        }

      }
    }

  }
  return(start_end_minute_full)
}
