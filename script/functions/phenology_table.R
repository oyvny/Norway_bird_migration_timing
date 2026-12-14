# Annual summaries used in the manuscript. Preserve the source's MTR ordering
# for ranked-night counts and its end-minus-start definition of window length.
phenology_table <- function(data, seasons = c("Spring", "Autumn")) {
  phenology_df_full <- NULL
  for (radar in unique(data$radar)) {
    for (year in unique(data$year)) {
      for (season in seasons) {
        data_season <- data %>%
          filter(.data$radar == .env$radar, .data$year == .env$year,
                 .data$season == .env$season) %>% ungroup() %>% arrange(migration_night)
        if (nrow(data_season) <= 60) next
        data_season <- data_season %>%
          mutate(vid_cumulative = cumsum(vid_nightly) / sum(vid_nightly))
        data_cumprop <- data_season %>% arrange(desc(mtr_nightly)) %>%
          mutate(vid_nightly_cumprop = cumsum(vid_nightly) / sum(vid_nightly))
        shortest_interval <- finding_shortest_date_interval(data_season, migration_prop = 0.5)
        phenology_df <- data.frame(
          radar = radar, year = year, season = season,
          total_passage_0.5 = data_season$migration_night[which.min(abs(data_season$vid_cumulative - 0.5))],
          n_days_50_perc = sum(data_cumprop$vid_nightly_cumprop < 0.5) + 1)
        phenology_df <- cbind(phenology_df, shortest_interval) %>%
          mutate(n_days_50_perc_migration_continous = as.numeric(difftime(
              end_shortest_continous_50_perc_date, start_shortest_continous_50_perc_date, units = "days")))
        phenology_df_full <- bind_rows(phenology_df_full, phenology_df)
      }
    }
  }
  phenology_df_full
}
