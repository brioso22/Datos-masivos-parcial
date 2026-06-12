#!/bin/bash
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INPUT_DIR="$BASE_DIR/input"
SCRIPTS_R_DIR="$BASE_DIR/scripts-R"
OUTPUT_DIR="$BASE_DIR/processed-data"
POD_TEMPLATE="$BASE_DIR/pod-template.yaml"

SELECTED_LOG="$1"
SELECTED_SCRIPT="$2"

if [ -z "$SELECTED_LOG" ] || [ -z "$SELECTED_SCRIPT" ]; then
    echo "❌ Error: Faltan parámetros. Uso: $0 [archivo.log] [script.R]"
    exit 1
fi

# 1. Limpieza estricta preventiva
kubectl delete pod r-log-static-processor --force --grace-period=0 2>/dev/null
kubectl delete configmap r-scripts-cm 2>/dev/null
kubectl delete configmap r-input-log-cm 2>/dev/null

# 2. Configuración e inyección de recursos
kubectl create configmap r-scripts-cm --from-file="$SCRIPTS_R_DIR/" >/dev/null
kubectl create configmap r-input-log-cm --from-file="$INPUT_DIR/$SELECTED_LOG" >/dev/null

if [[ "$SELECTED_SCRIPT" == *"seguridad"* || "$SELECTED_SCRIPT" == *"error"* ]]; then
    INTERNAL_JSON="resultado_seguridad.json"
    BASE_OUTPUT_NAME="auditoria_seguridad-$SELECTED_LOG"
elif [[ "$SELECTED_SCRIPT" == *"movil"* || "$SELECTED_SCRIPT" == *"recursos"* ]]; then
    INTERNAL_JSON="resultado_movil.json"
    BASE_OUTPUT_NAME="analisis_metricas-$SELECTED_LOG"
else
    INTERNAL_JSON="resultado_prueba.json"
    BASE_OUTPUT_NAME="volumen_trafico-$SELECTED_LOG"
fi

# 3. Lanzar Pod
kubectl apply -f "$POD_TEMPLATE" >/dev/null
kubectl wait --for=condition=Ready pod/r-log-static-processor --timeout=30s >/dev/null 2>&1

# 4. Ejecutar algoritmo internamente
kubectl exec r-log-static-processor -- Rscript "/app/scripts/$SELECTED_SCRIPT" "/data/input/$SELECTED_LOG"
EXEC_STATUS=$?

if [ $EXEC_STATUS -eq 0 ]; then
    BASE_FINAL_NAME="${BASE_OUTPUT_NAME%.*}"
    FINAL_JSON_NAME="${BASE_FINAL_NAME}.json"
    TARGET_PATH="$OUTPUT_DIR/$FINAL_JSON_NAME"

    if [ -f "$TARGET_PATH" ]; then
        counter=1
        while [ -f "$OUTPUT_DIR/${BASE_FINAL_NAME}(${counter}).json" ]; do
            ((counter++))
        done
        FINAL_JSON_NAME="${BASE_FINAL_NAME}(${counter}).json"
        TARGET_PATH="$OUTPUT_DIR/$FINAL_JSON_NAME"
    fi

    kubectl cp "r-log-static-processor:/data/output/$INTERNAL_JSON" "$TARGET_PATH" 2>/dev/null
    echo "SUCCESS:$FINAL_JSON_NAME"
else
    echo "❌ CRITICAL_ERROR"
    kubectl logs r-log-static-processor
fi

# 5. Desmantelar infraestructura limpia
kubectl delete -f "$POD_TEMPLATE" --force --grace-period=0 >/dev/null 2>&1
kubectl delete configmap r-scripts-cm >/dev/null 2>&1
kubectl delete configmap r-input-log-cm >/dev/null 2>&1
