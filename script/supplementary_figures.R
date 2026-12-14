# Run from the repository root: source("script/supplementary_figures.R")
.libPaths(c("R_library", .libPaths()))

library(dplyr)
library(ggplot2)
dir.create("outputs/figures", recursive = TRUE, showWarnings = FALSE)

# Figure S3 retains the source's >100-record species screen and half-year labels.
counts_seasonal_summary <- read.csv("data/lista_seasonal_counts.csv.gz") %>%
  mutate(season = factor(season, levels = c("spring", "autumn"), labels = c("Spring", "Autumn")))
figure_S3 <- ggplot(counts_seasonal_summary, aes(as.Date(yday - 1, origin = "2024-01-01"), n_birds)) +
  geom_line(linewidth = 0.35) + facet_wrap(~season, scales = "free_x") +
  scale_x_date(date_breaks = "1 month", date_labels = "%b") +
  labs(x = NULL, y = "Number of birds") + theme_bw(base_size = 9)
ggsave("outputs/figures/figure_S3_lista_counts.png", figure_S3, width = 6, height = 4, dpi = 300)

# Figure S1: monthly mean temperature, 2003-2022, from the supplied seNorge subset.
temp_df <- read.csv("data/monthly_temperature.csv.gz") %>%
  mutate(month = factor(month, levels = c(12, 1:5, 9:11), labels = month.name[c(12, 1:5, 9:11)]))
radar_xy <- read.csv("data/radars_utm33.csv.gz")
buffers <- NULL
for (i in seq_len(nrow(radar_xy))) {
  angle <- seq(0, 2 * pi, length.out = 181)
  buffers <- bind_rows(buffers, data.frame(radar = radar_xy$radar[i],
      x = radar_xy$x[i] + 35000 * cos(angle), y = radar_xy$y[i] + 35000 * sin(angle)))
}
figure_S1 <- ggplot(temp_df, aes(x, y)) + geom_raster(aes(fill = temperature)) +
  geom_path(data = buffers, aes(x, y, group = radar), inherit.aes = FALSE, linewidth = 0.25) +
  geom_point(data = radar_xy, aes(x, y), inherit.aes = FALSE, size = 0.6) +
  facet_wrap(~month, ncol = 3) + coord_equal() +
  scale_fill_gradient2(low = "#2c7bb6", mid = "white", high = "#d7191c", midpoint = 0,
                       name = "Temperature (C)") +
  scale_x_continuous(breaks = c(0, 250000, 500000), labels = c("0", "250", "500")) +
  scale_y_continuous(breaks = c(6500000, 6750000, 7000000), labels = c("6500", "6750", "7000")) +
  labs(x = "Easting (km; UTM 33)", y = "Northing (km)") + theme_bw(base_size = 7)
ggsave("outputs/figures/figure_S1_temperature.png", figure_S1, width = 6.3, height = 5.8, dpi = 300)
