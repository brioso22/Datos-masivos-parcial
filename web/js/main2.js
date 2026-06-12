/**
 * ====================================================================
 * PROJECT: LOG ANALYTICS DASHBOARD (SYSTEMS & NETWORKS AUDIT)
 * FILE: web/js/main2.js (MODULE: DYNAMIC REAL-TIME STREAMING)
 * ====================================================================
 */

// --- INSTANCIAS GLOBALES EXCLUSIVAS DEL FLUJO DINÁMICO ---
let graficaDinamica = null;
let intervaloSync = null; // Control del temporizador del pooling asíncrono

document.addEventListener('DOMContentLoaded', () => {
    // Sincronizar el estado del Pod dinámico al iniciar
    actualizarEstadoSaludDinamico();
    
    // Monitoreo en segundo plano del estado del Pod de red (cada 5 segundos)
    setInterval(actualizarEstadoSaludDinamico, 5000);

    // ====================================================================
    // 1. CONTROL DE INICIO DEL MOTOR DE RED (SSH STREAMING)
    // ====================================================================
    const botonConectar = document.getElementById('btn-start-dinamic');
    
    botonConectar?.addEventListener('click', () => {
        // Bloquear el botón e indicar carga para evitar Race Conditions en el canal SSH
        botonConectar.disabled = true;
        botonConectar.textContent = "⚡ Conectando...";
        
        // MOSTRAR LOADER DINÁMICO (Spinner de conexión en el HTML)
        document.getElementById('loader-dinamic')?.classList.remove('hidden');

        fetch('/api/dinamic/start', { method: 'POST' })
            .then(res => res.json())
            .then(data => {
                console.log("Motor dinámico iniciado con éxito:", data);
                
                // OCULTAR LOADER VISUAL AL CONECTAR CON ÉXITO
                document.getElementById('loader-dinamic')?.classList.add('hidden');
                
                // Actualizar interfaz visual del botón
                botonConectar.className = "btn btn-success";
                botonConectar.textContent = "🔌 Red Conectada";

                // Arrancar el intervalo de pooling si no existe una instancia previa en memoria
                if (!intervaloSync) {
                    intervaloSync = setInterval(sincronizarFlujoDinamico, 2000);
                }
            })
            .catch(err => {
                console.error("Error al arrancar el motor SSH:", err);
                // OCULTAR LOADER EN CASO DE CAÍDA
                document.getElementById('loader-dinamic')?.classList.add('hidden');
                alert("Error de conexión en la tubería SSH: " + err.message);
                
                // Restaurar botón para permitir reintento
                botonConectar.disabled = false;
                botonConectar.className = "btn btn-primary";
                botonConectar.textContent = "⚡ Conectar Red SSH e Iniciar";
            });
    });

    // ====================================================================
    // 2. INYECTAR LÍNEA MANUAL (SIMULACIÓN DE ATAQUES / TRÁFICO)
    // ====================================================================
    document.getElementById('btn-inject-dinamic')?.addEventListener('click', () => {
        const campoLinea = document.getElementById('input-line-dinamic');
        const lineaLog = campoLinea?.value.trim();
        
        if (!lineaLog) {
            alert("Por favor, escribe o pega una línea de log antes de enviar.");
            return;
        }

        fetch('/api/dinamic/inject', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ line: lineaLog })
        })
        .then(res => res.json())
        .then(data => {
            if (data.status === "injected") {
                campoLinea.value = ""; // Limpiar caja de texto de forma reactiva
                console.log("Tráfico local simulado inyectado con éxito.");
            }
        })
        .catch(err => console.error("Error en la inyección de log manual:", err));
    });

    // ====================================================================
    // 3. DETENER EL DEMONIO DINÁMICO Y LIBERAR HILOS
    // ====================================================================
    document.getElementById('btn-stop-dinamic')?.addEventListener('click', () => {
        // Matar el intervalo de JS inmediatamente para detener peticiones al servidor
        if (intervaloSync) {
            clearInterval(intervaloSync);
            intervaloSync = null;
        }
        
        fetch('/api/dinamic/stop', { method: 'POST' })
            .then(res => res.json())
            .then(data => {
                console.log("Motor dinámico apagado:", data);
                alert("Streaming detenido y descriptores de red liberados.");
                
                // Restaurar el botón de conexión a su estado nativo
                if (botonConectar) {
                    botonConectar.disabled = false;
                    botonConectar.className = "btn btn-primary"; 
                    botonConectar.textContent = "⚡ Conectar Red SSH e Iniciar";
                }
            })
            .catch(err => console.error("Error al apagar el motor dinámico:", err));
    });

    // ====================================================================
    // 4. DESCARGAR VOLCADO DE SESIÓN VIVO
    // ====================================================================
    document.getElementById('btn-download-dinamic')?.addEventListener('click', () => {
        window.location.href = '/api/dinamic/download';
    });
});

// ====================================================================
// CORE GRÁFICO: CONTROL DE CHART.JS EN LÍNEAS REACTIVAS (VIVO)
// ====================================================================
function renderizarGraficaDinamica(datosJSON) {
    const ctx = document.getElementById('canvasChartDinamico').getContext('2d');
    
    let datos = typeof datosJSON === 'string' ? JSON.parse(datosJSON) : datosJSON;
    
    if (datos && !Array.isArray(datos)) datos = [datos];
    if (!datos || datos.length === 0) return;
    
    const labels = datos.map(item => item.ip || "Desconocido");
    const valores = datos.map(item => item.intentos || 0);

    if (graficaDinamica) {
        graficaDinamica.destroy();
    }

    graficaDinamica = new Chart(ctx, {
        type: 'line',
        data: {
            labels: labels,
            datasets: [{
                label: 'Flujo de Tráfico en Tiempo Real (Peticiones/Seg)',
                data: valores,
                backgroundColor: 'rgba(255, 99, 132, 0.2)',
                borderColor: 'rgba(255, 99, 132, 1)',
                borderWidth: 2,
                tension: 0.2, // Curvatura suavizada para el flujo de red
                fill: true
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            animation: { duration: 350 }, // Animaciones rápidas para mantener fluidez en el refresco
            scales: {
                y: { 
                    beginAtZero: true, 
                    grid: { color: 'rgba(255, 255, 255, 0.05)' },
                    ticks: { precision: 0 }
                }
            }
        }
    });
}

// ====================================================================
// POOLING ASÍNCRONO Y CONSUMO DE ENDPOINTS DE SALUD
// ====================================================================
function sincronizarFlujoDinamico() {
    fetch('/api/dinamic/sync', { method: 'POST' })
        .then(res => res.json())
        .then(res => {
            // Actualizar la caja de texto/consola terminal embebida en la GUI
            const jsonDisplay = document.getElementById('json-live-display');
            if (jsonDisplay) {
                jsonDisplay.textContent = typeof res.data === 'string' ? res.data : JSON.stringify(res.data, null, 2);
            }
            // Re-renderizar la gráfica en tiempo real si el payload trae información válida
            if (res.data) {
                renderizarGraficaDinamica(res.data);
            }
        })
        .catch(err => console.error("Error en pooling de sincronización en vivo:", err));
}

function actualizarEstadoSaludDinamico() {
    fetch('/api/health')
        .then(res => res.json())
        .then(data => {
            const badgeDinamic = document.getElementById('badge-pod-dinamic');
            if (badgeDinamic) {
                badgeDinamic.textContent = data.dinamic_pod;
                badgeDinamic.className = data.dinamic_pod === "Running" ? "badge bg-success" : "badge bg-danger";
            }
        })
        .catch(err => console.error("Error leyendo constantes del Pod Dinámico:", err));
}
