#!/bin/bash
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCAL_LOG="$BASE_DIR/input/access.log"
LOCAL_JSON="$BASE_DIR/processed-data/stream_live.json"

if kubectl get pod r-log-dinamic-processor 2>/dev/null | grep -q "Running"; then
    kubectl cp "$LOCAL_LOG" "r-log-dinamic-processor:/data/input/access.log" >/dev/null 2>&1
    kubectl cp "r-log-dinamic-processor:/data/output/stream_live.json" "$LOCAL_JSON" >/dev/null 2>&1
    echo "SYNC_OK"
else
    echo "POD_OFFLINE"
fi
