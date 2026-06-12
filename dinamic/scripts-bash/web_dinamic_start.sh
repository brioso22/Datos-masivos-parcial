#!/bin/bash
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
POD_TEMPLATE="$BASE_DIR/pod-dinamic-template.yaml"
LOCAL_LOG="$BASE_DIR/input/access.log"
LOCAL_JSON="$BASE_DIR/processed-data/stream_live.json"

# --- CONFIGURACIÓN DE LA MÁQUINA REMOTA ---
REMOTE_USER="lisec"
REMOTE_IP="10.21.173.108"
REMOTE_LOG="/var/log/nginx/access.log" # Ruta real del log remoto

# Limpieza inicial estricta
kubectl delete pod r-log-dinamic-processor --force --grace-period=0 2>/dev/null
pkill -f "ssh.*tail -f" # Mata cualquier streaming huérfano previo
rm -f "$LOCAL_JSON"
cat /dev/null > "$LOCAL_LOG" # Inicializa el log local en blanco

# 🚀 INICIAR STREAMING EN RED (Bajo Demanda)
# Con -f mandamos el proceso al fondo, tail -n 0 lee solo lo que se genere desde AHORA
ssh -f $REMOTE_USER@$REMOTE_IP "cat $REMOTE_LOG" >> "$LOCAL_LOG" 2>&1 &

# Infraestructura Kubernetes
kubectl apply -f "$POD_TEMPLATE" >/dev/null
kubectl wait --for=condition=Ready pod/r-log-dinamic-processor --timeout=30s >/dev/null 2>&1

# Inyecciones de scripts al Pod
kubectl exec r-log-dinamic-processor -- mkdir -p /app/scripts /data/input /data/output
kubectl cp "$BASE_DIR/scripts-R/stream_analytics.R" "r-log-dinamic-processor:/app/scripts/stream_analytics.R"
kubectl cp "$LOCAL_LOG" "r-log-dinamic-processor:/data/input/access.log" >/dev/null 2>&1

# Motor R en background persistente dentro del Pod
kubectl exec r-log-dinamic-processor -- sh -c "nohup Rscript /app/scripts/stream_analytics.R > /tmp/r_stream.log 2>&1 &"
echo "STARTED"
