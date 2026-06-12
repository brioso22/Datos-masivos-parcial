#!/usr/bin/env Rscript

options(repos = c(CRAN = "https://cloud.r-project.org"))
if (!require("jsonlite", quietly = TRUE)) install.packages("jsonlite", quiet = TRUE)
if (!require("stringr", quietly = TRUE)) install.packages("stringr", quiet = TRUE)

library(jsonlite)
library(stringr)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("❌ Error: No se especificó el log.")

log_path <- args[1]
if (!file.exists(log_path)) stop("❌ Error: Archivo inexistente.")

# CONTRATO BASH: Coincidir con el bloque elif del orquestador bash
if (dir.exists("/data/output")) {
  output_json <- "/data/output/resultado_movil.json"
} else {
  output_json <- file.path(dirname(log_path), "resultado_movil.json")
}

lineas_log <- readLines(log_path, warn = FALSE)
if (length(lineas_log) == 0) {
  write("[]", file = output_json)
  quit(status = 0)
}

patron_recurso <- '"[A-Z]+\\s([^\\s\\?]+)'
matches <- str_match(lineas_log, patron_recurso)
recursos_extraidos <- matches[, 2]
recursos_extraidos <- recursos_extraidos[!is.na(recursos_extraidos)]

if (length(recursos_extraidos) == 0) {
  write("[]", file = output_json)
  quit(status = 0)
}

tabla_recursos <- sort(table(recursos_extraidos), decreasing = TRUE)
top_recursos <- head(tabla_recursos, 8)

df_recursos <- as.data.frame(top_recursos, stringsAsFactors = FALSE)
names(df_recursos) <- c("ip", "intentos")

write(toJSON(df_recursos, pretty = TRUE, auto_unbox = TRUE), file = output_json)
cat("SUCCESS:resultado_movil.json\n")
