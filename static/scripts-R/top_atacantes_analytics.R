#!/usr/bin/env Rscript

options(repos = c(CRAN = "https://cloud.r-project.org"))
if (!require("jsonlite", quietly = TRUE)) install.packages("jsonlite", quiet = TRUE)
if (!require("stringr", quietly = TRUE)) install.packages("stringr", quiet = TRUE)

library(jsonlite)
library(stringr)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("❌ Error: No se especificó el archivo log.")

log_path <- args[1]
if (!file.exists(log_path)) stop("❌ Error: Archivo no encontrado.")

# CONTRATO BASH: Forzar salida fija según el volumen mapeado en K8s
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

patron_ip <- "^([0-9a-fA-F\\.:]+)"
ips_extraidas <- str_extract(lineas_log, patron_ip)
ips_extraidas <- ips_extraidas[!is.na(ips_extraidas)]

if (length(ips_extraidas) == 0) {
  write("[]", file = output_json)
  quit(status = 0)
}

tabla_ips <- sort(table(ips_extraidas), decreasing = TRUE)
top_ips <- head(tabla_ips, 10)

df_top_ips <- as.data.frame(top_ips, stringsAsFactors = FALSE)
names(df_top_ips) <- c("ip", "intentos")

write(toJSON(df_top_ips, pretty = TRUE, auto_unbox = TRUE), file = output_json)
cat("SUCCESS:resultado_prueba.json\n")
