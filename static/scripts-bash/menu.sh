#!/bin/bash

# Guardar la ruta absoluta del inicio para evitar rupturas de directorios en el bucle
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INPUT_DIR="$BASE_DIR/input"
SCRIPTS_R_DIR="$BASE_DIR/scripts-R"
OUTPUT_DIR="$BASE_DIR/processed-data"
POD_TEMPLATE="$BASE_DIR/pod-template.yaml"

clear
echo "========================================================="
echo "    SISTEMA MIXTO DE PROCESAMIENTO DE LOGS - MODULO STATIC"
echo "========================================================="

# 1. Listar y seleccionar archivos .log
echo -e "\n[1] Buscando archivos .log disponibles en la carpeta input..."
cd "$INPUT_DIR" || exit
logs_files=(*.log)

if [ "${logs_files[0]}" == "*.log" ]; then
    echo "❌ Error: No se encontraron archivos con extensión .log en $INPUT_DIR"
    exit 1
fi

for i in "${!logs_files[@]}"; do
    echo "  $((i+1))) ${logs_files[$i]}"
done

read -p "Selecciona el número del archivo de logs a procesar: " log_choice
SELECTED_LOG="${logs_files[$((log_choice-1))]}"

if [ -z "$SELECTED_LOG" ]; then
    echo "❌ Selección inválida."
    exit 1
fi

# 2. Listar y seleccionar scripts de R
echo -e "\n[2] Buscando algoritmos analíticos disponibles en scripts-R..."
cd "$SCRIPTS_R_DIR" || exit
r_scripts=(*.R)

if [ "${r_scripts[0]}" == "*.R" ]; then
    echo "❌ Error: No se encontraron scripts de R en $SCRIPTS_R_DIR"
    exit 1
fi

for i in "${!r_scripts[@]}"; do
    echo "  $((i+1))) ${r_scripts[$i]}"
done

read -p "Selecciona el algoritmo de R que deseas ejecutar: " r_choice
SELECTED_SCRIPT="${r_scripts[$((r_choice-1))]}"

if [ -z "$SELECTED_SCRIPT" ]; then
    echo "❌ Selección inválida."
    exit 1
fi

echo -e "\nConfiguración lista para procesamiento:"
echo " 📂 Archivo Log: $SELECTED_LOG"
echo " ⚙️ Algoritmo R: $SELECTED_SCRIPT"
read -p "¿Deseas iniciar el procesamiento en Minikube ahora? (s/n): " confirm

if [[ "$confirm" != "s" && "$confirm" != "S" ]]; then
    echo "Procesamiento cancelado por el usuario."
    exit 0
fi

# --- LIMPIEZA DE ENTORNO PREVIO ---
echo -e "\n[3] Sincronizando recursos con el clúster de Kubernetes..."
kubectl delete pod r-log-static-processor --force --grace-period=0 2>/dev/null
kubectl delete configmap r-scripts-cm 2>/dev/null
kubectl delete configmap r-input-log-cm 2>/dev/null

# --- INYECCIÓN DINÁMICA MEDIANTE CONFIGMAPS ---
kubectl create configmap r-scripts-cm --from-file="$SCRIPTS_R_DIR/" >/dev/null
kubectl create configmap r-input-log-cm --from-file="$INPUT_DIR/$SELECTED_LOG" >/dev/null

# --- MAPEADO DINÁMICO HÍBRIDO (SE ADAPTA A CUALQUIER SCRIPT NUEVO) ---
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

# --- DESPLIEGUE DEL POD EN ESPERA ---
echo "🚀 Levantando contenedor de procesamiento estático..."
kubectl apply -f "$POD_TEMPLATE" >/dev/null

echo "⏳ Esperando que el entorno esté listo (Fase Running)..."
kubectl wait --for=condition=Ready pod/r-log-static-processor --timeout=30s >/dev/null 2>&1

# --- EJECUCIÓN DEL ALGORITMO DENTRO DEL CONTENEDOR VIVO ---
echo "⚙️ Ejecutando Rscript internamente..."
kubectl exec r-log-static-processor -- Rscript "/app/scripts/$SELECTED_SCRIPT" "/data/input/$SELECTED_LOG"
EXEC_STATUS=$?

# --- PROCESAMIENTO E INYECCIÓN DE VERSIONAMIENTO INCREMENTAL ---
if [ $EXEC_STATUS -eq 0 ]; then
    echo "📥 Extrayendo resultados hacia el almacenamiento local..."

    # Definir el nombre del archivo final sin la extensión .json original en la base
    LOG_CLEAN="${SELECTED_LOG%.*}"
    BASE_FINAL_NAME="${BASE_OUTPUT_NAME%.*}"
    
    FINAL_JSON_NAME="${BASE_FINAL_NAME}.json"
    TARGET_PATH="$OUTPUT_DIR/$FINAL_JSON_NAME"

    # Algoritmo de versionamiento incremental si el archivo ya existe
    if [ -f "$TARGET_PATH" ]; then
        counter=1
        while [ -f "$OUTPUT_DIR/${BASE_FINAL_NAME}(${counter}).json" ]; do
            ((counter++))
        done
        FINAL_JSON_NAME="${BASE_FINAL_NAME}(${counter}).json"
        TARGET_PATH="$OUTPUT_DIR/$FINAL_JSON_NAME"
    fi

    # Extraer el archivo en caliente de Kubernetes asignando el nuevo nombre secuencial
    kubectl cp "r-log-static-processor:/data/output/$INTERNAL_JSON" "$TARGET_PATH" 2>/dev/null

    if [ -f "$TARGET_PATH" ]; then
        echo -e "\n📊 ¡ÉXITO BRUTAL! Archivo JSON generado y guardado en:"
        echo "📂 $TARGET_PATH"
        echo "---------------------------------------------------------"
        head -n 12 "$TARGET_PATH"
        echo "---------------------------------------------------------"
    else
        echo "❌ Error al mover el JSON extraído del pod."
    fi
else
    echo "❌ Fallo crítico: El script de R colapsó por inconsistencias en el formato de datos."
    echo "Logs internos del contenedor:"
    kubectl logs r-log-static-processor
fi

# --- BAJAR Y LIMPIAR LA INFRAESTRUCTURA INMEDIATAMENTE (ORDEN ESTÁTICA) ---
echo -e "\n[4] Bajando y limpiando pods de procesamiento del clúster..."
kubectl delete -f "$POD_TEMPLATE" --force --grace-period=0 >/dev/null 2>&1
kubectl delete configmap r-scripts-cm >/dev/null 2>&1
kubectl delete configmap r-input-log-cm >/dev/null 2>&1

echo "========================================================="
read -p "¿Deseas realizar otro análisis con diferentes parámetros? (s/n): " loop_choice
if [[ "$loop_choice" == "s" || "$loop_choice" == "S" ]]; then
    # Regresar a la ruta absoluta de origen antes de reiniciar para evitar bucles corruptos
    cd "$BASE_DIR" || exit
    exec "$BASE_DIR/scripts-bash/menu.sh"
else
    echo "Saliendo del entorno del proyecto final. ¡Buen trabajo, Marcos!"
fi
