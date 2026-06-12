#!/bin/bash

# Configuración de rutas relativas locales
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
POD_TEMPLATE="$BASE_DIR/pod-dinamic-template.yaml"
LOCAL_LOG="$BASE_DIR/input/access.log"
LOCAL_JSON="$BASE_DIR/processed-data/stream_live.json"

clear
echo "========================================================="
echo "   SISTEMA MIXTO DE PROCESAMIENTO DE LOGS - MODULO DINAMIC"
echo "========================================================="

echo -e "\n[1] Sincronizando recursos con el clúster de Kubernetes..."
kubectl delete pod r-log-dinamic-processor --force --grace-period=0 2>/dev/null
rm -f "$LOCAL_JSON"
touch "$LOCAL_LOG"

echo "🚀 Levantando contenedor de procesamiento dinámico..."
kubectl apply -f "$POD_TEMPLATE" >/dev/null

echo "⏳ Esperando que el entorno esté listo (Fase Running)..."
kubectl wait --for=condition=Ready pod/r-log-dinamic-processor --timeout=30s >/dev/null 2>&1

echo "📥 Inyectando algoritmos analíticos dentro del contenedor..."
kubectl exec r-log-dinamic-processor -- mkdir -p /app/scripts /data/input /data/output
kubectl cp "$BASE_DIR/scripts-R/stream_analytics.R" "r-log-dinamic-processor:/app/scripts/stream_analytics.R"
kubectl cp "$LOCAL_LOG" "r-log-dinamic-processor:/data/input/access.log" >/dev/null 2>&1

# Lanzar RScript en background interno de forma persistente
kubectl exec r-log-dinamic-processor -- sh -c "nohup Rscript /app/scripts/stream_analytics.R > /tmp/r_stream.log 2>&1 &"

echo -e "\n🔥 ¡PROCESAMIENTO EN TIEMPO REAL INICIADO!"
echo "📂 Escuchando flujos en: dinamic/input/access.log"
echo "📊 Actualizando en: dinamic/processed-data/stream_live.json"
echo "---------------------------------------------------------"

# Limpieza total del búfer de entrada
read -t 1 -n 10000 discard

while true; do
  # Envío sincrónico del log plano al contenedor
  kubectl cp "$LOCAL_LOG" "r-log-dinamic-processor:/data/input/access.log" >/dev/null 2>&1
  
  # Extracción del JSON estructurado procesado por R hacia el host local
  kubectl cp "r-log-dinamic-processor:/data/output/stream_live.json" "$LOCAL_JSON" >/dev/null 2>&1
  
  # Imprimir menú limpio usando borrado completo de línea de terminal ANSI
  printf "\r\033[K🟢 Analizando flujos en vivo... Escribe 'stop' y presiona [ENTER] para apagar: "
  
  read -t 1 user_input
  if [[ "$user_input" == "stop" ]]; then
    break
  fi
done

echo -e "\n\n[2] Bajando y limpiando infraestructura del clúster..."
kubectl delete -f "$POD_TEMPLATE" --force --grace-period=0 >/dev/null 2>&1

echo "========================================================="
echo "¡Infraestructura dinámicamente liberada!"
echo "========================================================="
