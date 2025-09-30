#!/bin/bash
# ========================================================================
# Script de Mantenimiento y Rendimiento (1vCPU, 1GB RAM)
# Incluye: Ajuste de workers, limpieza de logs y actualización de sistema.
# ========================================================================

# Variables
ODOO_CONF="/etc/odoo/odoo.conf"
ODOO_LOGS="/var/log/odoo"
MAX_MEMORY_MB=1024
VCPUS=1

log_info() { echo -e "\033[0;32m[INFO] $1\033[0m"; }
log_error() { echo -e "\033[0;31m[ERROR] $1\033[0m"; }

# Función para calcular workers (basado en la recomendación de Odoo, adaptado a 1vCPU)
# workers = 2 * VCPUS + 1  --> Odoo recomienda (2*1 + 1 = 3), pero con 1GB RAM se reduce.
# Para 1vCPU, 1GB RAM: Se recomienda 2 workers (1 por CPU + 1 para cron).
calculate_workers() {
    # Fórmula conservadora para 1GB de RAM:
    # 1 worker por CPU + 1 worker para tareas de fondo.
    # Dado el límite de 1GB, estableceremos 2 workers fijos.
    echo 2
}

# 1. Ajuste de Rendimiento (Workers)
log_info "Ajustando configuración de Odoo para el rendimiento (1vCPU, 1GB RAM)..."
if [ ! -f "$ODOO_CONF" ]; then
    log_error "Archivo de configuración $ODOO_CONF no encontrado. Abortando ajuste de workers."
else
    # Configuración de rendimiento conservadora para 1GB de RAM
    WORKERS=$(calculate_workers)
    MEM_HARD=$((768 * 1024 * 1024)) # 768MB en bytes
    MEM_SOFT=$((614 * 1024 * 1024)) # 614MB en bytes

    # Uso de sed para reemplazar o añadir las configuraciones
    # Nota: El script de instalación ya las añadió, esto asegura que siempre estén correctas.
    sudo sed -i '/^workers/d' "$ODOO_CONF"
    sudo sed -i '/^limit_memory_hard/d' "$ODOO_CONF"
    sudo sed -i '/^limit_memory_soft/d' "$ODOO_CONF"
    sudo sed -i '/^max_cron_threads/d' "$ODOO_CONF"

    echo "workers = $WORKERS" | sudo tee -a "$ODOO_CONF" > /dev/null
    echo "limit_memory_hard = $MEM_HARD" | sudo tee -a "$ODOO_CONF" > /dev/null
    echo "limit_memory_soft = $MEM_SOFT" | sudo tee -a "$ODOO_CONF" > /dev/null
    echo "max_cron_threads = 1" | sudo tee -a "$ODOO_CONF" > /dev/null

    log_info "Configuración de workers actualizada: Workers=$WORKERS."
fi

# 2. Mantenimiento del Sistema y Paquetes
log_info "Ejecutando mantenimiento y limpieza del sistema..."
sudo apt update && sudo apt upgrade -y || log_error "Fallo al actualizar paquetes."
sudo apt autoremove -y && sudo apt autoclean || log_info "Limpieza de paquetes completada."

# 3. Limpieza de Logs
log_info "Rotando y limpiando logs de Odoo y del sistema..."
# Limpia logs muy grandes de Odoo
sudo truncate -s 0 "$ODOO_LOGS"/odoo-server.log 2>/dev/null
# Limpia logs de Journalctl con comandos de mantenimiento
sudo journalctl --vacuum-time=7d # Mantiene logs solo por 7 días

# 4. Finalización
log_info "Reiniciando Odoo para aplicar la nueva configuración de workers..."
sudo systemctl restart odoo || log_error "Fallo al reiniciar Odoo."

log_info "Mantenimiento y Ajuste de Rendimiento COMPLETADO."
log_info "El sistema está optimizado para 1vCPU y 1GB RAM."