FROM rocker/r-ver:4.3.3

# 1. Instalar dependencias del sistema indispensables para manejo de texto, red y certificados
RUN apt-get update && apt-get install -y --no-install-recommends \
    libxml2-dev \
    libssl-dev \
    libcurl4-openssl-dev \
    procps \
    && rm -rf /var/lib/apt/lists/*

# 2. Configurar el repositorio de Posit (RSPM) para descargar BINARIOS precompilados de Ubuntu
# Esto evita compilar desde código fuente y asegura que Tidyverse se instale completo en segundos
RUN R -e "options(repos = c(CRAN = 'https://packagemanager.posit.co/cran/__linux__/jammy/latest')); install.packages(c('tidyverse', 'jsonlite'))"

# 3. Crear la estructura de directorios necesaria para el módulo estático
RUN mkdir -p /data/input /data/output /app/scripts

WORKDIR /app

# Comando por defecto para verificar que R y Tidyverse están listos
CMD ["Rscript", "-e", "library(tidyverse); cat('🚀 Tidyverse cargado con éxito sin errores.\n')"]
