#!/usr/bin/env Rscript

# ====================================================================
# SCRIPT R: AUDITORÍA DE CÓDIGOS DE ESTADO HTTP Y ERRORES
# ====================================================================

options(repos = c(CRAN = "https://cloud.r-project.org"))

if (!require("jsonlite", quietly = TRUE)) install.packages("jsonlite", quiet = TRUE)
if (!require("stringr", quietly = TRUE)) install.packages("stringr", quiet = TRUE)

library(jsonlite)
library(stringr)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) {
  stop("❌ Error: No se proporcionó el archivo de logs como argumento.")
}

log_path <- args[1]

if (!file.exists(log_path)) {
  stop(paste("❌ Error: El archivo no existe en la ruta:", log_path))
}

lineas_log <- readLines(log_path, warn = FALSE)

if (length(lineas_log) == 0) {
  write("[]", file = "/data/output/resultado_seguridad.json")
  quit(status = 0)
}

# --- EXTRACTOR DE CÓDIGOS HTTP ---
# Captura el código numérico de 3 dígitos que va después de la petición HTTP
patron_codigo <- '"\\s(\\d{3})\\s\\d+'

codigos_extraidos <- c()

for (linea in lineas_log) {
  match <- str_match(linea, patron_codigo)
  if (!is.na(match[1, 2])) {
    codigos_extraidos <- c(codigos_extraidos, paste("HTTP Status", match[1, 2]))
  }
}

if (length(codigos_extraidos) == 0) {
  write("[]", file = "/data/output/resultado_seguridad.json")
  quit(status = 0)
}

# --- PROCESAMIENTO ANALÍTICO ---
tabla_codigos <- table(codigos_extraidos)
df_codigos <- as.data.frame(tabla_codigos, stringsAsFactors = FALSE)

# HOMOLOGACIÓN PARA CHART.JS:
# ip -> El código de estado (Eje X)
# intentos -> La cantidad de veces que ocurrió ese estado (Eje Y)
names(df_codigos) <- c("ip", "intentos")

# Ordenar de mayor a menor frecuencia de aparición
df_codigos <- df_codigos[order(-df_codigos$intentos), ]

# --- EXPORTACIÓN ---
json_final <- toJSON(df_codigos, pretty = TRUE, auto_unbox = TRUE)

# Guardar en la salida destinada al módulo estático histórico de seguridad
write(json_final, file = "/data/output/resultado_seguridad.json")

cat("🛡️ Análisis de respuestas HTTP completado. Códigos detectados:", nrow(df_codigos), "\n")
