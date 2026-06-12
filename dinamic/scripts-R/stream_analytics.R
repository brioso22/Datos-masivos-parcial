library(tidyverse)
library(jsonlite)

input_file <- "/data/input/access.log"
output_file <- "/data/output/stream_live.json"

cat("🚀 Motor dinámico analizando logs planos...\n")

# Forzar inicialización del archivo JSON estructurado vacío
if (!file.exists(output_file)) {
  write_json(tibble(ip = character(), intentos = numeric()), output_file, pretty = TRUE)
}

last_line_read <- 0

while (TRUE) {
  if (file.exists(input_file)) {
    lineas_totales <- read_lines(input_file)
    total_lineas <- length(lineas_totales)
    
    # Manejar truncados o recreaciones de logs
    if (total_lineas < last_line_read) {
      last_line_read <- 0
    }
    
    if (total_lineas > last_line_read) {
      nuevas_lineas <- lineas_totales[(last_line_read + 1):total_lineas]
      nuevas_lineas <- nuevas_lineas[nuevas_lineas != ""]
      
      if (length(nuevas_lineas) > 0) {
        # Parsear las IPs de las líneas planas de access.log
        df_delta <- tibble(raw_line = nuevas_lineas) %>%
          mutate(
            ip = str_extract(raw_line, "^[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}")
          ) %>%
          filter(!is.na(ip)) %>%
          group_by(ip) %>%
          summarise(nuevos_intentos = n(), .groups = "drop")
        
        if (nrow(df_delta) > 0) {
          # Carga segura del histórico local interno
          historico <- tryCatch({
            fromJSON(output_file)
          }, error = function(e) {
            tibble(ip = character(), intentos = numeric())
          })
          
          if (nrow(historico) > 0 && "ip" %in% names(historico)) {
            df_acumulado <- full_join(as_tibble(historico), df_delta, by = "ip") %>%
              mutate(
                intentos = coalesce(as.numeric(intentos), 0) + coalesce(as.numeric(nuevos_intentos), 0)
              ) %>%
              select(ip, intentos) %>%
              arrange(desc(intentos))
          } else {
            df_acumulado <- df_delta %>% rename(intentos = nuevos_intentos) %>% arrange(desc(intentos))
          }
          
          write_json(df_acumulado, output_file, pretty = TRUE, auto_unbox = TRUE)
        }
      }
      last_line_read <- total_lineas
    }
  }
  Sys.sleep(1)
}
