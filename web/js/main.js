/**
 * ====================================================================
 * PROJECT: LOG ANALYTICS DASHBOARD (SYSTEMS & NETWORKS AUDIT)
 * FILE: web/js/main.js (MODULE: STATIC BATCH PROCESSING)
 * ====================================================================
 */

// --- INSTANCIA GLOBAL PARA LA GRÁFICA ESTÁTICA ---
let graficaEstatica = null;

document.addEventListener('DOMContentLoaded', () => {
    // Inicializar inventario de archivos logs, scripts y resultados históricos
    cargarArchivosEstaticos();
    actualizarEstadoSaludEstatico();
    
    // Monitoreo del estado de infraestructura dedicado (cada 5 segundos)
    setInterval(actualizarEstadoSaludEstatico, 5000);

    // Escuchar cambios en el selector de JSON para habilitar o deshabilitar la descarga
    document.getElementById('select-json-estatico')?.addEventListener('change', (e) => {
        const botonDescarga = document.getElementById('btn-download-static');
        if (botonDescarga) {
            botonDescarga.disabled = !e.target.value;
        }
    });

    // ====================================================================
    // 1. CARGAR NUEVO ARCHIVO DE LOG (.LOG)
    // ====================================================================
    document.getElementById('btn-upload-static')?.addEventListener('click', () => {
        const fileInput = document.getElementById('input-file-static');
        if (!fileInput || fileInput.files.length === 0) {
            alert("Por favor, selecciona un archivo .log primero.");
            return;
        }
        
        const formData = new FormData();
        formData.append('file', fileInput.files[0]);

        fetch('/api/static/upload', { method: 'POST', body: formData })
            .then(res => res.json())
            .then(data => {
                if (data.error) throw new Error(data.error);
                alert(`Archivo subido con éxito: ${data.file}`);
                cargarArchivosEstaticos(); // Recargar los dropdowns inmediatamente
            })
            .catch(err => alert("Error al subir archivo: " + err.message));
    });

    // ====================================================================
    // 2. PROCESAR DATOS EN CLÚSTER K8S (MINIKUBE)
    // ====================================================================
    document.getElementById('btn-run-static')?.addEventListener('click', () => {
        const log = document.getElementById('select-log-static')?.value;
        const script = document.getElementById('select-script-static')?.value;
        
        if (!log || !script) {
            alert("Selecciona un archivo Log y un Script de R.");
            return;
        }

        // ACTIVAR LOADER VISUAL: Quitar la clase 'hidden' para mostrar el spinner
        document.getElementById('loader-static')?.classList.remove('hidden');

        fetch('/api/static/run', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ log, script })
        })
        .then(res => res.json())
        .then(data => {
            // DESACTIVAR LOADER VISUAL al finalizar
            document.getElementById('loader-static')?.classList.add('hidden');

            if (data.status === "success") {
                alert(`Procesamiento completado con éxito en Minikube.`);
                cargarArchivosEstaticos(); // Actualizar la lista de JSONs históricos
            } else {
                alert("Aviso de orquestación: Kubernetes está inicializando los recursos o el Pod tardó en responder. Comprueba el estado de los Pods antes de reintentar.");
            }
        })
        .catch(err => {
            document.getElementById('loader-static')?.classList.add('hidden');
            alert("Error crítico en el servidor de control: " + err);
        });
    });

    // ====================================================================
    // 3. VISUALIZACIÓN Y REPORTES HISTÓRICOS
    // ====================================================================
    document.getElementById('btn-graficar-estatico')?.addEventListener('click', () => {
        const archivoJSON = document.getElementById('select-json-estatico')?.value;
        if (!archivoJSON) {
            alert("Selecciona un archivo JSON procesado histórico.");
            return;
        }

        fetch(`/api/static/view/${archivoJSON}`)
            .then(res => {
                if (!res.ok) throw new Error(`El servidor respondió con código ${res.status} (Archivo no encontrado)`);
                return res.json();
            })
            .then(datos => {
                renderizarGraficaEstatica(datos);
            })
            .catch(err => {
                console.error(err);
                alert("Error al cargar datos del JSON estático: " + err.message);
            });
    });

    // ====================================================================
    // 4. NUEVO: DESCARGAR ARCHIVO JSON SELECCIONADO
    // ====================================================================
    document.getElementById('btn-download-static')?.addEventListener('click', () => {
        const archivoJSON = document.getElementById('select-json-estatico')?.value;
        if (!archivoJSON) {
            alert("Por favor, selecciona un archivo JSON de la lista para descargarlo.");
            return;
        }
        // Redirección directa al endpoint seguro que tolera paréntesis de app.py
        window.location.href = `/api/static/download/${archivoJSON}`;
    });
});

// ====================================================================
// CORE GRÁFICO: CONTROL DE CHART.JS CON TOLERANCIA MULTI-VARIABLE
// ====================================================================
function renderizarGraficaEstatica(datosJSON) {
    const ctx = document.getElementById('canvasChartEstatico').getContext('2d');
    
    let datos = typeof datosJSON === 'string' ? JSON.parse(datosJSON) : datosJSON;
    
    if (datos && !Array.isArray(datos) && datos.data) {
        datos = datos.data;
    }
    
    if (datos && !Array.isArray(datos)) {
        datos = [datos];
    }
    
    if (!datos || datos.length === 0) {
        alert("El archivo JSON seleccionado no contiene registros mapeables estructurados.");
        return;
    }
    
    const labels = datos.map(item => item.ip || item.resource || item.error || item.recurso || "Desconocido");
    const valores = datos.map(item => item.intentos || item.cantidad || item.conteo || item.peticiones || 0);

    if (graficaEstatica) {
        graficaEstatica.destroy();
    }

    graficaEstatica = new Chart(ctx, {
        type: 'bar',
        data: {
            labels: labels,
            datasets: [{
                label: 'Métricas e Impactos Detectados (R Módulo Batch)',
                data: valores,
                backgroundColor: 'rgba(54, 162, 235, 0.6)',
                borderColor: 'rgba(54, 162, 235, 1)',
                borderWidth: 1
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            scales: {
                y: { 
                    beginAtZero: true, 
                    grid: { color: 'rgba(255, 255, 255, 0.05)' },
                    ticks: { precision: 0 }
                },
                x: { grid: { display: false } }
            }
        }
    });
}

// ====================================================================
// FUNCIONES DE ACTUALIZACIÓN DE SELECTS E INFRAESTRUCTURA
// ====================================================================
function cargarArchivosEstaticos() {
    fetch('/api/static/files')
        .then(res => res.json())
        .then(data => {
            const selectLog = document.getElementById('select-log-static');
            const selectScript = document.getElementById('select-script-static');
            const selectJson = document.getElementById('select-json-estatico');
            const botonDescarga = document.getElementById('btn-download-static');

            if (selectLog && data.logs) {
                selectLog.innerHTML = data.logs.map(f => `<option value="${f}">${f}</option>`).join('');
            }
            if (selectScript && data.scripts) {
                selectScript.innerHTML = data.scripts.map(f => `<option value="${f}">${f}</option>`).join('');
            }
            if (selectJson && data.results) {
                if (data.results.length > 0) {
                    selectJson.innerHTML = data.results.map(f => `<option value="${f}">${f}</option>`).join('');
                    if (botonDescarga) botonDescarga.disabled = false;
                } else {
                    selectJson.innerHTML = '<option value="">No hay archivos procesados</option>';
                    if (botonDescarga) botonDescarga.disabled = true;
                }
            }
        })
        .catch(err => console.error("Error al poblar inventario estático:", err));
}

function actualizarEstadoSaludEstatico() {
    fetch('/api/health')
        .then(res => res.json())
        .then(data => {
            const badgeK8s = document.getElementById('badge-minikube');
            const badgeStatic = document.getElementById('badge-pod-static');

            if (badgeK8s) {
                badgeK8s.textContent = data.minikube;
                badgeK8s.className = data.minikube === "Online" ? "badge bg-success" : "badge bg-danger";
            }
            if (badgeStatic) {
                badgeStatic.textContent = data.static_pod;
                badgeStatic.className = data.static_pod === "Running" ? "badge bg-success" : "badge bg-danger";
            }
        })
        .catch(err => console.error("Error leyendo salud de pods (Módulo Estático):", err));
}
