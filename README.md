# Sistema Mixto de Auditoría Log y Respuesta de Red 📊

Este sistema es un entorno integrado de analítica avanzada para infraestructura informática y telecomunicaciones, diseñado para automatizar la recolección, orquestación y visualización estadística de códigos de error, vectores de ataque y flujos de tráfico en servidores web y de aplicaciones.

## 🛠️ Arquitectura Teconológica
- **Orquestación de Contenedores:** Kubernetes (`K3s` / `Minikube`) para la gestión efímera y distribuida de cargas de trabajo.
- **Motor Analítico:** Entornos contenerizados en `R` (`Tidyverse` y `Jsonlite`) para el procesamiento robusto de volúmenes de datos planos.
- **Back-End de Control:** API en `Python` (`Flask`) con mecanismos de seguridad contra Path Traversal y gestión asíncrona de subprocesos Bash.
- **Front-End Reactivo:** Interfaz gráfica web estilizada bajo temática de consola cyberpunk, utilizando `Chart.JS` para renderizado dinámico en tiempo real mediante pooling asíncrono.

---

## 📂 Estructura de Directorios del Espacio de Trabajo

```text
proyecto-final/
├── dinamic/                       # MÓDULO DE STREAMING EN TIEMPO REAL
│   ├── input/                     # Repositorio de la tubería de logs de red
│   │   └── access.log
│   ├── pod-dinamic-template.yaml  # Manifiesto de aprovisionamiento de Kubernetes
│   ├── processed-data/            # Buffer local del JSON emitido por R
│   │   └── stream_live.json
│   ├── scripts-bash/              # Scripts de automatización y enlace de red SSH
│   │   ├── menu_dinamic.sh
│   │   ├── web_dinamic_start.sh
│   │   ├── web_dinamic_stop.sh
│   │   └── web_dinamic_sync.sh
│   └── scripts-R/                 # Motor lógico incremental de streaming
│       └── stream_analytics.R
├── static/                        # MÓDULO DE PROCESAMIENTO HISTÓRICO BATCH
│   ├── Dockerfile                 # Imagen base con RSPM y dependencias del sistema
│   ├── input/                     # Archivos .log históricos cargados
│   │   └── access.log
│   ├── pod-template.yaml          # Plantilla del Pod con mapeo dinámico de ConfigMaps
│   ├── processed-data/            # Directorio de reportes JSON versionados
│   ├── scripts-bash/              # Orquestadores de flujos y versionamiento incremental
│   │   ├── menu.sh
│   │   └── web_static.sh
│   └── scripts-R/                 # Algoritmos específicos de auditoría matemática
│       ├── codigos_error_analytics.R
│       ├── picos_horas_analytics.R
│       ├── recursos_criticos_analytics.R
│       ├── seguridad_fuerzabruta_analytics.R
│       └── top_atacantes_analytics.R
└── web/                           # CONTROLADOR DE LA INTERFAZ WEB GENERAL
    ├── app.py                     # API REST del Back-End en Flask
    ├── index.html                 # Cuadro de mando (Dashboard) principal
    └── js/                        # Controladores de interfaces y gráficos
        ├── main.js                # Lógica asíncrona Batch
        └── main2.js               # Lógica reactiva de Streaming en Vivo
