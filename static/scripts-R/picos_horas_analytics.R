#!/usr/bin/env Rscript

options(repos = c(CRAN = "https://cloud.r-project.org"))
if (!require("jsonlite", quietly = TRUE)) install.packages("jsonlite", quiet = TRUE)
if (!require("stringr", quietly = TRUE)) install.packages("stringr", quiet = TRUE)

library(jsonlite)
library(stringr)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("❌ Error: Falta argumento log.")

log_path <- args[1]
if (!file.exists(log_path)) stop("❌ Error: Archivo no válido.")

# CONTRATO BASH: Caída en bloque else general
if (dir.exists("/data/output")) {
  output_json <- "/data/output/resultado_prueba.json"
} else {
  output_json <- file.path(dirname(log_path), "resultado_prueba.json")
}

lineas_log <- readLines(log_path, warn = FALSE)
if (length(lineas_log) == 0) {
  write("[]", file = output_json)
  quit(status = 0)
}

patron_hora <- "\\[\\d{2}/[A-Za-z]{3}/\\d{4}:(\\d{2}):"
matches <- str_match(lineas_log, patron_hora)
horas_extraidas <- matches[, 2]
horas_extraidas <- horas_extraidas[!is.na(horas_extraidas)]

if (length(horas_extraidas) == 0) {
  write("[]", file = output_json)
  quit(status = 0)
}

horas_formateadas <- paste0(horas_extraidas, ":00 Hrs")
tabla_horas <- table(horas_formateadas)
df_horas <- as.data.frame(tabla_horas, stringsAsFactors = FALSE)
names(df_horas) <- c("ip", "intentos")

df_horas <- df_horas[order(df_horas$ip), ]

write(toJSON(df_horas, pretty = TRUE, auto_unbox = TRUE), file = output_json)
cat("SUCCESS:resultado_prueba.json\n")
