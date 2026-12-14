# Reproduce the radar phenology analysis for the revised manuscript.
# Run from the repository root: Rscript --vanilla script/analysis.R

.libPaths(c("R_library", .libPaths()))

library(dplyr)
library(tidyr)
library(lubridate)
library(ggplot2)
library(broom)
options(dplyr.summarise.inform = FALSE)
Sys.setenv(TZ = "Europe/Oslo")
set.seed(20261204) # No stochastic analyses; recorded for reproducible extensions.

radars <- c("nobml", "nohgb", "nohur")
years <- 2020:2024
seasons <- c("Spring", "Autumn")
start_Spring <- "-03-01 00:00:00"
end_Spring <- "-07-01 00:00:00"
start_Autumn <- "-08-01 00:00:00"
end_Autumn <- "-12-01 00:00:00"
out_folder <- "outputs/"
for (folder in c("tables", "figures")) {
  dir.create(file.path(out_folder, folder), recursive = TRUE, showWarnings = FALSE)
}

source("script/functions/calculate_nightly_mtr.R")
source("script/functions/delineate_migration_season.R")
source("script/functions/finding_shortest_date_interval.R")
source("script/functions/finding_shortest_minute_interval.R")
source("script/functions/start_end_minute_thresholds.R")
source("script/functions/phenology_table.R")

radar_labels <- c(nobml = "Southwest (nobml)",
                  nohgb = "South-central (nohgb)", nohur = "Southeast (nohur)")
add_radar_labels <- function(df) {
  df %>% mutate(radar_label = factor(radar_labels[radar], levels = radar_labels))
}
my_theme <- theme_bw() + theme(
  axis.text = element_text(size = 5.6), axis.title = element_text(size = 8),
  plot.title = element_text(face = "bold"),
  legend.title = element_text(size = rel(0.55)),
  legend.text = element_text(size = rel(0.55)),
  legend.key.size = grid::unit(0.45, "lines"),
  strip.text = element_text(face = "bold", size = 6.15),
  plot.margin = margin(1, 1, 1, 1))
month_breaks <- c(0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
month_labels <- c("Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec", "")

# 1. Read nocturnal ten-minute scans and retain the source's early snapshot.
# The source calculates diel timing from this snapshot, before rain filtering
# and density reconstruction.
# CSV timestamps are Unix seconds, retaining fractional-second precision.
data_int <- read.csv("data/nocturnal_scans.csv.gz", stringsAsFactors = FALSE) %>%
  mutate(datetime = as.POSIXct(datetime, origin = "1970-01-01", tz = "Europe/Oslo"),
         sunset = as.POSIXct(sunset, origin = "1970-01-01", tz = "Europe/Oslo"),
         sunrise = as.POSIXct(sunrise, origin = "1970-01-01", tz = "Europe/Oslo"),
         date = as.Date(date)) %>%
  group_by(radar, season, year, migration_night) %>%
  mutate(time_since_sunset = as.numeric(difftime(datetime, sunset[1], units = "mins")),
         time_before_sunrise = as.numeric(difftime(last(sunrise), datetime, units = "mins")),
         hours_since_sunset = time_since_sunset / 60,
         hours_before_sunrise = time_before_sunrise / 60) %>%
  ungroup() %>%
  mutate(season = factor(season, levels = c("spring", "autumn"), labels = seasons)) %>%
  add_radar_labels()

profile_summary <- read.csv("data/profile_scan_summary.csv.gz", stringsAsFactors = FALSE) %>%
  mutate(datetime = as.POSIXct(datetime, origin = "1970-01-01", tz = "Europe/Oslo"))
data_int_migration_season_full <- NULL
for (current_year in years) {
  data_int_migration_season <- data_int %>% filter(
    (season == "Spring" & date >= as.POSIXct(paste0(current_year, start_Spring)) &
       date < as.POSIXct(paste0(current_year, end_Spring))) |
    (season == "Autumn" & date >= as.POSIXct(paste0(current_year, start_Autumn)) &
       date < as.POSIXct(paste0(current_year, end_Autumn))))
  data_int_migration_season_full <- bind_rows(data_int_migration_season_full, data_int_migration_season)
}

# 2. Apply the source precipitation rule to integrated intensities at nobml.
# Threshold comparisons are >= in the code, whereas manuscript prose says >.
# Retain the original local clock-time keys: repeated October DST hours share
# a rain flag.
rain_contaminated <- profile_summary %>%
  filter(n_dbz7 > 10) %>%
  mutate(radar_datetime_ID = paste(radar, datetime, sep = "_")) %>%
  pull(radar_datetime_ID)
data_int <- data_int %>%
  left_join(profile_summary, by = c("radar", "datetime")) %>%
  mutate(radar_datetime_ID = paste(radar, datetime, sep = "_"),
         rain7 = radar_datetime_ID %in% rain_contaminated,
         rain = rain7 | (radar == "nobml" & season == "Spring" & !is.na(n_dbz2) & n_dbz2 > 10),
         vid = ifelse(radar == "nobml" & rain, 0, vid),
         mtr = ifelse(radar == "nobml" & rain, 0, mtr))

mtr_nightly_summary_full <- calculate_nightly_mtr(data = data_int) %>%
  mutate(yday = yday(date)) %>% add_radar_labels()
round_cols <- c("mtr", "vid", "night_duration", "potential_scans", "n_available_scans",
                "mtr_nightly", "vid_nightly", "prop_scans_available")
mtr_nightly_summary_full[, round_cols] <-
  apply(mtr_nightly_summary_full[, round_cols], 2, function(x) round(x, 4))
mtr_nightly_summary <- delineate_migration_season(mtr_nightly_summary_full) %>%
  calculate_nightly_mtr(data_type = "mtr_summary")

# 3. Select initial VID-ranked peak nights and apply the original reconstruction.
# Use the profile input's own night ID. Missing profile joins remain NA and are
# removed below, matching the original notebook's ifelse()/filter() behaviour.
# The profile summary contains altitude-weighted eta/11 replacements below the
# actual 400 m source cutoff. The source applies replacement only if >1 bins
# qualify, and it uses the general rain flag at every radar.
mtr_nightly_summary_top50 <- mtr_nightly_summary %>%
  group_by(radar, year, season) %>% arrange(radar, year, season, desc(vid_nightly)) %>%
  mutate(vid_cumulative_peak_days = cumsum(vid_nightly) / sum(vid_nightly)) %>%
  slice(1:which.max(vid_cumulative_peak_days > 0.5)) %>%
  mutate(ID_peak = paste(radar, year, migration_night, sep = "_"))

data_int <- data_int %>%
  mutate(ID_peak = paste(radar, profile_year, profile_migration_night, sep = "_"),
         correct_dens = ifelse(is.na(n_reconstructed_bins), NA,
           ID_peak %in% mtr_nightly_summary_top50$ID_peak & !rain7 & n_reconstructed_bins > 1),
         vid = ifelse(correct_dens, vid_reconstructed, vid)) %>% filter(!is.na(vid))

# 4. Recalculate nightly activity: mean VID multiplied by night length in hours.
mtr_nightly_summary_full <- calculate_nightly_mtr(data_int) %>%
  mutate(yday = yday(date)) %>% add_radar_labels()
mtr_nightly_summary_full[, round_cols] <-
  apply(mtr_nightly_summary_full[, round_cols], 2, function(x) round(x, 4))
mtr_nightly_summary <- delineate_migration_season(mtr_nightly_summary_full) %>%
  calculate_nightly_mtr(data_type = "mtr_summary")

mtr_nightly_summary_average <- mtr_nightly_summary %>%
  group_by(radar, radar_label, season, migration_night) %>%
  summarise(mtr_nightly = mean(mtr_nightly), vid_nightly = mean(vid_nightly)) %>%
  group_by(radar, season) %>%
  mutate(mtr_cumulative = cumsum(mtr_nightly) / sum(mtr_nightly),
         vid_cumulative = cumsum(vid_nightly) / sum(vid_nightly))

# 5. Seasonal windows, ranked nights, and interannual variability.
# The helper retains the source's MTR ordering when accumulating VID for ranked
# nights, and end-start duration for continuous periods.
phenology_df <- phenology_table(data = mtr_nightly_summary, seasons = seasons) %>%
  mutate(start_shortest_continous_50_perc_yday = yday(start_shortest_continous_50_perc_date),
         end_shortest_continous_50_perc_yday = yday(end_shortest_continous_50_perc_date),
         season = factor(season, levels = seasons))
phenology_df_average <- phenology_df %>% group_by(radar, season) %>%
  summarise(across(where(is.numeric), ~ round(mean(.x, na.rm = TRUE), 0))) %>%
  mutate(year = 2025) # Plotting label for the multi-year mean, not a sampled year.
phenology_df_full <- bind_rows(phenology_df_average, phenology_df[, names(phenology_df_average)])
phenology_df_spring <- phenology_df %>% filter(season == "Spring")
phenology_df_autumn <- phenology_df %>% filter(season == "Autumn")

# S3: SD is the SD of dates in the original code, not SD of absolute deviations.
phenology_df_summary <- phenology_df %>% group_by(radar, season) %>%
  summarise(start_50_diff_mean = mean(abs(mean(start_shortest_continous_50_perc_yday) - start_shortest_continous_50_perc_yday)),
            start_50_sd = sd(start_shortest_continous_50_perc_yday),
            end_50_diff_mean = mean(abs(mean(end_shortest_continous_50_perc_yday) - end_shortest_continous_50_perc_yday)),
            end_50_sd = sd(end_shortest_continous_50_perc_yday))
write.csv(phenology_df_summary, file.path(out_folder, "tables/table_S3_interannual_variability.csv"), row.names = FALSE)

# S4: preserve cumulative(max)-cumulative(min), which omits the first night.
mtr_nightly_summary_50_perc_continuous_yearly <- mtr_nightly_summary %>%
  left_join(phenology_df_average %>% select(radar, season,
      start_shortest_continous_50_perc_yday, end_shortest_continous_50_perc_yday),
      by = c("radar", "season")) %>%
  filter(migration_night >= start_shortest_continous_50_perc_yday,
         migration_night <= end_shortest_continous_50_perc_yday) %>%
  group_by(radar, season, year) %>%
  summarise(total_migration = max(vid_cumulative) - min(vid_cumulative))
write.csv(mtr_nightly_summary_50_perc_continuous_yearly,
          file.path(out_folder, "tables/table_S4_migration_in_mean_window.csv"), row.names = FALSE)

# 6. Within-night timing: source snapshot, source rounding, and source filtering.
data_int_migration_season_full <- data_int_migration_season_full %>%
  mutate(time_since_sunset = ifelse(time_since_sunset > 20 * 60, time_since_sunset - 24 * 60, time_since_sunset),
         hours_since_sunset = time_since_sunset / 60,
         time_since_sunset_round = floor(time_since_sunset / 10) * 10,
         radar_year_migration_night_ID = paste(radar, year, migration_night, sep = "_")) %>%
  group_by(radar, year, migration_night) %>% mutate(night_id = cur_group_id()) %>% ungroup()
mtr_nightly_summary <- mtr_nightly_summary %>%
  mutate(radar_year_migration_night_ID = paste(radar, year, migration_night, sep = "_"))

# Figure 5 uses bin means rounded to nearest 10 minutes; windows use floor.
# Bin means are normalized by the sum of bin means (not the pooled sum of VID).
diel_pattern_sunset_summary <- data_int_migration_season_full %>%
  mutate(time_since_sunset_round = round(time_since_sunset / 10) * 10) %>%
  group_by(radar, season, time_since_sunset_round) %>%
  summarise(vid = mean(vid), n = n()) %>%
  filter(n > 10) %>% group_by(radar, season) %>%
  mutate(vid_scaled = vid / sum(vid), hours_since_sunset = time_since_sunset_round / 60) %>%
  add_radar_labels()

diel_pattern_sunset_thresholds <- start_end_minute_thresholds(
  data = data_int_migration_season_full, radars = radars, thresholds = 0.5)
diel_pattern_sunset_thresholds_complete <- diel_pattern_sunset_thresholds %>%
  mutate(radar_year_migration_night_ID = paste(radar, year, migration_night, sep = "_"),
         duration = ((end_50 - start_50) + 10) / 60) %>%
  left_join(mtr_nightly_summary %>% ungroup() %>% select(radar_year_migration_night_ID,
       vid_nightly, vid_cumulative_peak, night_duration), by = "radar_year_migration_night_ID") %>%
  filter(vid_cumulative_peak < 0.9) %>% mutate(perc_of_night = duration / night_duration)

# S7 pools retained nights across years; S8 uses a separate annual summary.
diel_pattern_sunset_thresholds_complete_summary <- diel_pattern_sunset_thresholds_complete %>%
  group_by(radar, season) %>%
  summarise(mean_perc_of_night = weighted.mean(perc_of_night, vid_nightly) * 100,
            mean_duration = weighted.mean(duration, vid_nightly))
diel_pattern_sunset_thresholds_complete_summary_yearly <- diel_pattern_sunset_thresholds_complete %>%
  group_by(radar, year, season) %>%
  summarise(mean_perc_of_night = weighted.mean(perc_of_night, vid_nightly) * 100,
            mean_duration = weighted.mean(duration, vid_nightly))
write.csv(diel_pattern_sunset_thresholds_complete_summary,
          file.path(out_folder, "tables/table_S7_within_night_concentration.csv"), row.names = FALSE)
write.csv(diel_pattern_sunset_thresholds_complete_summary_yearly,
          file.path(out_folder, "tables/within_night_concentration_yearly.csv"), row.names = FALSE)

# 7. Statistical models. Preserve formula order and the source's Type I ANOVA.
anova_core <- aov(n_days_50_perc_migration_continous ~ season * radar, data = phenology_df)
anova_50 <- aov(n_days_50_perc ~ season * radar, data = phenology_df)
mod <- aov(mean_perc_of_night ~ radar * season, data = diel_pattern_sunset_thresholds_complete_summary_yearly)
write.csv(tidy(anova_core), file.path(out_folder, "tables/table_S5_anova_core_duration.csv"), row.names = FALSE)
write.csv(tidy(anova_50), file.path(out_folder, "tables/table_S6_anova_ranked_nights.csv"), row.names = FALSE)
write.csv(tidy(mod), file.path(out_folder, "tables/table_S8_anova_within_night.csv"), row.names = FALSE)
anova_table_start_end_dates <- bind_rows(
  tidy(aov(start_shortest_continous_50_perc_yday ~ radar, data = phenology_df_spring)) %>% mutate(season = "Spring", boundary = "Start"),
  tidy(aov(end_shortest_continous_50_perc_yday ~ radar, data = phenology_df_spring)) %>% mutate(season = "Spring", boundary = "End"),
  tidy(aov(start_shortest_continous_50_perc_yday ~ radar, data = phenology_df_autumn)) %>% mutate(season = "Autumn", boundary = "Start"),
  tidy(aov(end_shortest_continous_50_perc_yday ~ radar, data = phenology_df_autumn)) %>% mutate(season = "Autumn", boundary = "End"))
write.csv(anova_table_start_end_dates, file.path(out_folder, "tables/table_S2_anova_start_end.csv"), row.names = FALSE)
cor_df <- mtr_nightly_summary %>% group_by(radar) %>%
  summarise(r = cor(vid_nightly, mtr_nightly), n = n())
write.csv(cor_df, file.path(out_folder, "tables/table_S1_vid_mtr_correlation.csv"), row.names = FALSE)

# 8. Main manuscript figures and MTR supplementary figure.

# Figure 2: annual and rounded multi-year mean core periods.
phenology_df_full <- phenology_df_full %>%
  mutate(radar_num = as.numeric(factor(radar, levels = c("nohur", "nohgb", "nobml"))),
         year_num_50 = radar_num + as.numeric(factor(year)) / 7) %>% add_radar_labels()
figure_2 <- phenology_df_full %>% mutate(year = factor(year, levels = 2020:2025)) %>%
  ggplot(aes(x = total_passage_0.5, xmin = start_shortest_continous_50_perc_yday,
             xmax = end_shortest_continous_50_perc_yday, y = year_num_50, color = year)) +
  geom_pointrange() + facet_wrap(~season, scales = "free", nrow = 1) +
  scale_x_continuous(breaks = cumsum(month_breaks), labels = month_labels) +
  scale_y_continuous(breaks = c(1.4, 2.4, 3.4),
      labels = c("Southeast (nohur)", "South-central\n(nohgb)", "Southwest (nobml)")) +
  scale_color_manual(values = c("2020" = "#0072B2", "2021" = "#E69F00", "2022" = "#009E73",
      "2023" = "#D55E00", "2024" = "#CC79A7", "2025" = "#000000"),
      name = "Year", labels = function(x) ifelse(x == 2025, "Average", x)) +
  guides(color = guide_legend(reverse = TRUE)) + my_theme +
  theme(axis.title = element_blank())
ggsave(file.path(out_folder, "figures/figure_2_core_periods.png"), figure_2, width = 6, height = 4, dpi = 300)

# Figure 3: each year's series and the mean series scaled by its own maximum.
# Retain the source annotation: it is mean nightly VID-hours, not mean scan VID.
mtr_nightly_summary <- mtr_nightly_summary %>% group_by(radar, season, year) %>%
  mutate(vid_nightly_scaled_max = vid_nightly / max(vid_nightly),
         mtr_nightly_scaled_max = mtr_nightly / max(mtr_nightly))
mtr_nightly_summary_average <- mtr_nightly_summary_average %>% group_by(radar, season) %>%
  mutate(vid_nightly_scaled_max = vid_nightly / max(vid_nightly),
         mtr_nightly_scaled_max = mtr_nightly / max(mtr_nightly))
mtr_seasonal_summary <- mtr_nightly_summary %>% group_by(radar_label, season) %>%
  summarise(mean_vid = paste("vid =", round(mean(vid_nightly), 1)),
            mean_mtr = paste("mtr =", round(mean(mtr_nightly), 1))) %>%
  mutate(x = ifelse(season == "Autumn", 338, 164.5), y = 0.91)
figure_3 <- ggplot(mtr_nightly_summary) +
  geom_line(aes(migration_night, vid_nightly_scaled_max, color = factor(year)), alpha = 0.45, linewidth = 0.35) +
  geom_line(data = mtr_nightly_summary_average,
            aes(migration_night, vid_nightly_scaled_max, color = "Mean"), linewidth = 0.45) +
  geom_text(data = mtr_seasonal_summary, aes(x, y, label = mean_vid), hjust = 1, size = 2.4, color = "cornflowerblue") +
  facet_grid(radar_label ~ season, scales = "free") +
  scale_color_manual(values = c("black", viridisLite::viridis(length(unique(mtr_nightly_summary$year)))),
                     breaks = c("Mean", rev(levels(factor(mtr_nightly_summary$year))))) +
  scale_x_continuous(breaks = cumsum(month_breaks), labels = month_labels) +
  labs(x = NULL, y = "Relative nightly migration density", color = "Year") + my_theme
ggsave(file.path(out_folder, "figures/figure_3_seasonal_vid.png"), figure_3, width = 6, height = 4, dpi = 300)

# Figure 4: rounded mean number of nights, annual SD, and source denominators.
phenology_df_50_perc <- phenology_df %>% add_radar_labels() %>%
  pivot_longer(c(n_days_50_perc, n_days_50_perc_migration_continous),
               names_to = "threshold_type", values_to = "n_days") %>%
  group_by(radar, radar_label, season, threshold_type) %>%
  summarise(n_days_sd = round(sd(n_days), 2), n_days = round(mean(n_days), 0)) %>%
  mutate(proportion_of_season = round(n_days / ifelse(season == "Spring", 120, 122) * 100),
         threshold_type = factor(threshold_type,
             levels = c("n_days_50_perc_migration_continous", "n_days_50_perc")))
figure_4 <- ggplot(phenology_df_50_perc, aes(radar_label, n_days, fill = threshold_type)) +
  geom_col(position = position_dodge(0.9)) +
  geom_errorbar(aes(ymin = n_days - n_days_sd, ymax = n_days + n_days_sd),
                position = position_dodge(0.9), width = 0.2) +
  geom_text(aes(y = n_days + n_days_sd + 0.8, label = sprintf("%d (%d%%)", n_days, proportion_of_season)),
            position = position_dodge(0.9), vjust = -0.3, size = 1.84) +
  facet_wrap(~season) + scale_fill_manual(values = c("#9fc8c8", "#298c8c")) +
  labs(x = NULL, y = "N nights") + my_theme + theme(legend.position = "none")
ggsave(file.path(out_folder, "figures/figure_4_seasonal_concentration.png"), figure_4, width = 6, height = 4, dpi = 300)

# Figure 5: source MTR-ranked peak nights, with per-night normalized VID.
mtr_nightly_summary_top50 <- mtr_nightly_summary %>%
  group_by(radar, year, season) %>% arrange(radar, year, season, desc(mtr_nightly)) %>%
  mutate(vid_cumulative_peak_days = cumsum(vid_nightly) / sum(vid_nightly)) %>%
  slice(1:which.max(vid_cumulative_peak_days > 0.5))
data_int_migration_season_full <- data_int_migration_season_full %>%
  group_by(radar, year, season, migration_night) %>% mutate(vid_scaled = vid / sum(vid))
data_int_migration_season_full_peak_50 <- data_int_migration_season_full %>%
  filter(radar_year_migration_night_ID %in% mtr_nightly_summary_top50$radar_year_migration_night_ID,
         (season == "Spring" & hours_since_sunset < 14) | (season == "Autumn" & hours_since_sunset < 16))
prop_scans_available_summary <- data_int_migration_season_full %>%
  filter((season == "Spring" & hours_since_sunset < 14) | (season == "Autumn" & hours_since_sunset < 16)) %>%
  group_by(radar, season, time_since_sunset_round) %>% summarise(n = n()) %>%
  mutate(prop_nights_available = n / max(n)) %>% add_radar_labels()
figure_5 <- diel_pattern_sunset_summary %>%
  filter((season == "Spring" & hours_since_sunset < 14) | (season == "Autumn" & hours_since_sunset < 16)) %>%
  ggplot() +
  geom_line(data = data_int_migration_season_full_peak_50,
            aes(hours_since_sunset, vid_scaled, group = night_id), alpha = 0.18, linewidth = 0.5) +
  geom_line(aes(hours_since_sunset, vid_scaled), color = "coral3", linewidth = 0.95) +
  geom_tile(data = prop_scans_available_summary,
            aes(time_since_sunset_round / 60, -0.005, fill = prop_nights_available), height = 0.008, width = 0.5) +
  facet_grid(radar_label ~ season, scales = "free") +
  scale_fill_viridis_c(option = "D", direction = -1, name = "Proportion\nof nights") +
  scale_x_continuous(breaks = seq(0, 16, 2)) + coord_cartesian(ylim = c(0, 0.1)) +
  labs(x = "Hours since sunset", y = "Proportion of nightly migration") + my_theme
ggsave(file.path(out_folder, "figures/figure_5_within_night_timing.png"), figure_5, width = 6, height = 4, dpi = 300)

figure_S2 <- ggplot(mtr_nightly_summary) +
  geom_line(aes(migration_night, mtr_nightly_scaled_max, color = factor(year)), alpha = 0.45, linewidth = 0.35) +
  geom_line(data = mtr_nightly_summary_average,
            aes(migration_night, mtr_nightly_scaled_max, color = "Mean"), linewidth = 0.45) +
  geom_text(data = mtr_seasonal_summary, aes(x, y, label = mean_mtr), hjust = 1, size = 2.4, color = "cornflowerblue") +
  facet_grid(radar_label ~ season, scales = "free") +
  scale_color_manual(values = c("black", viridisLite::viridis(length(unique(mtr_nightly_summary$year)))),
                     breaks = c("Mean", rev(levels(factor(mtr_nightly_summary$year))))) +
  scale_x_continuous(breaks = cumsum(month_breaks), labels = month_labels) +
  labs(x = NULL, y = "Relative nightly MTR", color = "Year") + my_theme
ggsave(file.path(out_folder, "figures/figure_S2_seasonal_mtr.png"), figure_S2, width = 6, height = 4, dpi = 300)

# 9. Check essential counts and record the analysis environment.
stopifnot(nrow(phenology_df) == 28, !any(phenology_df$radar == "nobml" & phenology_df$year == 2020))
print(mtr_nightly_summary %>% count(radar, year, season))
capture.output(sessionInfo(), file = file.path(out_folder, "sessionInfo.txt"))
cat("Analysis complete. Results are in outputs/.\n")
