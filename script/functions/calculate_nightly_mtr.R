calculate_nightly_mtr <- function(data, scan_interval = 10, data_type = "vpts"){
  if(data_type == "vpts"){
    mtr_nightly_summary <- data %>%
      group_by(radar, year, season, migration_night) %>%
      summarise(mtr = mean(mtr, na.rm = T),
                vid = mean(vid, na.rm = T),
                night_duration = night_duration[1],
                potential_scans = (night_duration * 60) / scan_interval,
                n_available_scans = n()) %>%
      mutate(mtr_nightly = mtr * night_duration,
             vid_nightly = vid * night_duration,
             prop_scans_available = n_available_scans / potential_scans,
             date = as.Date(migration_night - 1, origin = paste0(year, "-01-01"))) %>%
      group_by(radar, year, season) %>%
      arrange(radar, year, season, migration_night) %>%
      drop_na(vid_nightly) %>%
      mutate(
        mtr_cumulative = cumsum(mtr_nightly) / sum(mtr_nightly, na.rm = T),
        mtr_cumulative_sum = cumsum(mtr_nightly),
        vid_cumulative = cumsum(vid_nightly) / sum(vid_nightly, na.rm = T),
        vid_cumulative_sum = cumsum(vid_nightly)) %>%
      group_by(radar, year, season) %>%
      arrange(radar, year, season, desc(mtr_nightly)) %>%
      mutate(mtr_cumulative_peak = cumsum(mtr_nightly) / sum(mtr_nightly),
             mtr_cumulative_peak_day_nr = 1:n()) %>%
      group_by(radar, year, season) %>%
      arrange(radar, year, season, desc(vid_nightly)) %>%
      mutate(vid_cumulative_peak = cumsum(vid_nightly) / sum(vid_nightly),
             vid_cumulative_peak_day_nr = 1:n()) %>%
      arrange(radar, year, season, migration_night)
  } else {
    mtr_nightly_summary <- data %>%
      group_by(radar, year, season) %>%
      arrange(radar, year, season, migration_night) %>%
      drop_na(vid_nightly) %>%
      mutate(
        mtr_cumulative = cumsum(mtr_nightly) / sum(mtr_nightly, na.rm = T),
        mtr_cumulative_sum = cumsum(mtr_nightly),
        vid_cumulative = cumsum(vid_nightly) / sum(vid_nightly, na.rm = T),
        vid_cumulative_sum = cumsum(vid_nightly)) %>%
      group_by(radar, year, season) %>%
      arrange(radar, year, season, desc(mtr_nightly)) %>%
      mutate(mtr_cumulative_peak = cumsum(mtr_nightly) / sum(mtr_nightly),
             mtr_cumulative_peak_day_nr = 1:n()) %>%
      group_by(radar, year, season) %>%
      arrange(radar, year, season, desc(vid_nightly)) %>%
      mutate(vid_cumulative_peak = cumsum(vid_nightly) / sum(vid_nightly),
             vid_cumulative_peak_day_nr = 1:n()) %>%
      arrange(radar, year, season, migration_night)
  }
  return(mtr_nightly_summary)
}
