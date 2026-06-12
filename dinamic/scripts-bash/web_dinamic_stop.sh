#!/bin/bash
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
POD_TEMPLATE="$BASE_DIR/pod-dinamic-template.yaml"

# 1. Desmantelar Pod en Kubernetes
kubectl delete -f "$POD_TEMPLATE" --force --grace-period=0 >/dev/null 2>&1

# 2. Interrumpir el flujo SSH de red de forma segura
pkill -f "ssh.*tail -f"

echo "STOPPED"
