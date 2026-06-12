library(tidyverse)
library(jsonlite)

args <- commandArgs(trailingOnly = TRUE)
input_file <- ifelse(length(args) > 0, args[1], "/data/input/access-f.log")
output_file <- "/data/output/resultado_seguridad.json"

if (!file.exists(input_file)) stop("Archivo no encontrado.", call. = FALSE)

lineas <- read_lines(input_file) %>% keep(~ .x != "" & !str_detect(.x, "^#"))

df <- tibble(raw_line = lineas) %>%
  mutate(
    ip = str_extract(raw_line, "[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}"),
    ip = if_else(is.na(ip), "Sistema / Local", ip),
    status_code = str_extract(raw_line, "(?<=\\s)[1-5]\\d\\d(?=\\s)"),
    nivel_app = str_extract(raw_line, "(?<= \\[)(WARNING|ERROR|CRITICAL)(?=\\])")
  ) %>%
  filter(status_code %in% c("401", "403", "404", "500") | nivel_app %in% c("ERROR", "CRITICAL"))

if (nrow(df) > 0) {
  df %>%
    group_by(ip) %>%
    summarise(
      total_incidentes = n(),
      codigos_detectados = list(unique(na.omit(c(status_code, nivel_app)))),
      .groups = "drop"
    ) %>%
    arrange(desc(total_incidentes)) %>%
    write_json(output_file, pretty = TRUE, auto_unbox = TRUE)
} else {
  tibble(estado = "Seguro", mensaje = "Cero patrones de fuerza bruta detectados.") %>%
    write_json(output_file, pretty = TRUE)
}

cat("✅ Script [Fuerza Bruta Seguridad] ejecutado.\n")
