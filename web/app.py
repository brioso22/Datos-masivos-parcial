import os
import subprocess
import re
from flask import Flask, jsonify, request, send_from_directory

app = Flask(__name__)

# Configuración de Rutas Absolutas basadas en la estructura real de tu workspace
BASE_PROJECT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
STATIC_DIR = os.path.normpath(os.path.join(BASE_PROJECT, "static"))
DINAMIC_DIR = os.path.normpath(os.path.join(BASE_PROJECT, "dinamic"))
WEB_DIR = os.path.normpath(os.path.join(BASE_PROJECT, "web"))

@app.after_request
def add_cors_headers(response):
    response.headers['Access-Control-Allow-Origin'] = '*'
    response.headers['Access-Control-Allow-Headers'] = 'Content-Type'
    response.headers['Access-Control-Allow-Methods'] = 'GET, POST, OPTIONS'
    return response

# --- ENRUTAMIENTO NATIVO DE LA INTERFAZ WEB ---
@app.route('/')
def serve_index():
    return send_from_directory(WEB_DIR, 'index.html')

@app.route('/js/<path:path>')
def serve_js(path):
    return send_from_directory(os.path.join(WEB_DIR, 'js'), path)

@app.route('/css/<path:path>')
def serve_css(path):
    return send_from_directory(os.path.join(WEB_DIR, 'css'), path)

# --- ENDPOINTS DE CONTROL Y SALUD ---
@app.route('/api/health', methods=['GET'])
def get_health():
    try:
        # Añadimos timeout estricto de 3 segundos para evitar bloqueos TCP si Minikube se apaga
        pods = subprocess.check_output(
            ["kubectl", "get", "pods", "-o", "jsonpath={.items[*].metadata.name}"],
            stderr=subprocess.DEVNULL,
            timeout=3
        ).decode('utf-8')

        return jsonify({
            "minikube": "Online",
            "static_pod": "Running" if re.search(r"\br-log-static-processor\b", pods) else "Offline",
            "dinamic_pod": "Running" if re.search(r"\br-log-dinamic-processor\b", pods) else "Offline"
        })
    except (subprocess.TimeoutExpired, subprocess.CalledProcessError, Exception):
        return jsonify({
            "minikube": "Offline",
            "static_pod": "Offline",
            "dinamic_pod": "Offline"
        })

# --- MÓDULO ESTÁTICO (BATCH) ---
@app.route('/api/static/files', methods=['GET'])
def list_static_files():
    try:
        logs = [f for f in os.listdir(os.path.join(STATIC_DIR, "input")) if f.endswith('.log')]
    except: logs = []
    try:
        scripts = [f for f in os.listdir(os.path.join(STATIC_DIR, "scripts-R")) if f.endswith('.R')]
    except: scripts = []
    try:
        results = [f for f in os.listdir(os.path.join(STATIC_DIR, "processed-data")) if f.endswith('.json')]
    except: results = []
    return jsonify({"logs": logs, "scripts": scripts, "results": results})

@app.route('/api/static/upload', methods=['POST'])
def upload_static_log():
    if 'file' not in request.files: return jsonify({"error": "No file"}), 400
    file = request.files['file']
    if file.filename == '' or not file.filename.endswith('.log'): return jsonify({"error": "Invalid format"}), 400
    
    # Preservamos el nombre real para evitar descalces con archivos clonados de navegadores
    filename = file.filename
    dest_path = os.path.join(STATIC_DIR, "input")
    os.makedirs(dest_path, exist_ok=True)
    file.save(os.path.join(dest_path, filename))
    return jsonify({"status": "uploaded", "file": filename})

@app.route('/api/static/run', methods=['POST'])
def run_static():
    data = request.json or {}
    log = data.get('log')
    script = data.get('script')
    if not log or not script: return jsonify({"error": "Missing params"}), 400

    script_path = os.path.join(STATIC_DIR, "scripts-bash", "web_static.sh")
    res = subprocess.run([script_path, log, script], capture_output=True, text=True)

    if "SUCCESS" in res.stdout:
        output_name = res.stdout.strip().split(":")[-1]
        return jsonify({"status": "success", "result_file": output_name})
    return jsonify({"status": "error", "logs": res.stdout + res.stderr}), 500

# --- CONTROL DE VISUALIZACIÓN SEGURO (CON SOPORTE PARA PARÉNTESIS) ---
@app.route('/api/static/view/<path:filename>', methods=['GET'])
def view_static_json(filename):
    try:
        directory = os.path.join(STATIC_DIR, "processed-data")
        target_path = os.path.abspath(os.path.join(directory, filename))
        
        # Validación Path Traversal estricta: previene lecturas fuera de processed-data
        if os.path.commonpath([directory, target_path]) != directory:
            return jsonify({"error": "Acceso denegado"}), 403
            
        return send_from_directory(directory, filename, as_attachment=False)
    except Exception as e:
        return jsonify({"error": str(e)}), 404

@app.route('/api/static/download/<path:filename>', methods=['GET'])
def download_static_result(filename):
    try:
        directory = os.path.join(STATIC_DIR, "processed-data")
        target_path = os.path.abspath(os.path.join(directory, filename))
        
        if os.path.commonpath([directory, target_path]) != directory:
            return jsonify({"error": "Acceso denegado"}), 403
            
        return send_from_directory(directory, filename, as_attachment=True)
    except Exception as e:
        return jsonify({"error": str(e)}), 404

# --- MÓDULO DINÁMICO (STREAMING VIVO) ---
@app.route('/api/dinamic/start', methods=['POST'])
def start_dinamic():
    script_path = os.path.join(DINAMIC_DIR, "scripts-bash", "web_dinamic_start.sh")
    res = subprocess.run([script_path], capture_output=True, text=True)
    return jsonify({"status": "started", "output": res.stdout.strip()})

@app.route('/api/dinamic/sync', methods=['POST'])
def sync_dinamic():
    script_path = os.path.join(DINAMIC_DIR, "scripts-bash", "web_dinamic_sync.sh")
    res = subprocess.run([script_path], capture_output=True, text=True)
    json_path = os.path.join(DINAMIC_DIR, "processed-data", "stream_live.json")

    data = "[]"
    if os.path.exists(json_path):
        with open(json_path, 'r') as f:
            try:
                content = f.read().strip()
                if content: data = content
            except: pass
    return jsonify({"status": res.stdout.strip() if res.returncode == 0 else "SYNC_WAIT", "data": data})

@app.route('/api/dinamic/inject', methods=['POST'])
def inject_dinamic_log():
    raw_log_line = request.json.get('line') if request.json else None
    if not raw_log_line: return jsonify({"error": "No line data"}), 400
    log_dir = os.path.join(DINAMIC_DIR, "input")
    os.makedirs(log_dir, exist_ok=True)
    with open(os.path.join(log_dir, "access.log"), "a") as f:
        f.write(raw_log_line + "\n")
    return jsonify({"status": "injected"})

@app.route('/api/dinamic/stop', methods=['POST'])
def stop_dinamic():
    script_path = os.path.join(DINAMIC_DIR, "scripts-bash", "web_dinamic_stop.sh")
    res = subprocess.run([script_path], capture_output=True, text=True)
    return jsonify({"status": "stopped"})

@app.route('/api/dinamic/download', methods=['GET'])
def download_dinamic_result():
    return send_from_directory(os.path.join(DINAMIC_DIR, "processed-data"), "stream_live.json", as_attachment=True)

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000)
