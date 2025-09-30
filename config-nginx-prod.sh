#!/bin/bash
# ================================================================
# Script de Configuración Nginx (Control Profesional)
# Incluye: Verificación, Detección de Dominio/IP, Preparación SSL.
# ================================================================

# Variables
ODOO_PORT="8069"
IP_ADDRESS=$(hostname -I | awk '{print $1}') # Obtiene la IP local
DOMAIN_OR_IP="$1" # Primer argumento: dominio o IP pública

log_info() { echo -e "\033[0;32m[INFO] $1\033[0m"; }
log_warn() { echo -e "\033[0;33m[WARN] $1\033[0m"; }
log_error() { echo -e "\033[0;31m[ERROR] $1\033[0m"; exit 1; }

# === 1. Verificación e Instalación de Nginx ===
if ! command -v nginx &> /dev/null; then
    log_info "Nginx no está instalado. Instalando Nginx..."
    sudo apt update
    sudo apt install -y nginx || log_error "Fallo al instalar Nginx."
fi

# === 2. Verificación de Argumentos y Modo ===
if [ -z "$DOMAIN_OR_IP" ]; then
    log_warn "No se proporcionó dominio ni IP. Usando la IP local $IP_ADDRESS en modo HTTP."
    MODE="IP"
    SERVER_NAME="$IP_ADDRESS"
    CONF_FILE="/etc/nginx/sites-available/odoo-ip"
elif [[ "$DOMAIN_OR_IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
    log_info "Detectado: Modo IP Pública."
    MODE="IP"
    SERVER_NAME="$DOMAIN_OR_IP"
    CONF_FILE="/etc/nginx/sites-available/odoo-ip"
else
    log_info "Detectado: Modo Dominio (Preparado para SSL)."
    MODE="DOMAIN"
    SERVER_NAME="$DOMAIN_OR_IP"
    CONF_FILE="/etc/nginx/sites-available/odoo-domain"
fi

# === 3. Generación del Archivo de Configuración ===
if [ "$MODE" == "IP" ]; then
    log_info "Generando configuración Nginx en modo IP Pública (HTTP/80)..."
    sudo tee "$CONF_FILE" > /dev/null <<EOF
server {
    listen 80;
    server_name $SERVER_NAME;

    proxy_read_timeout 720s;
    proxy_connect_timeout 720s;
    proxy_send_timeout 720s;

    proxy_set_header X-Forwarded-Host \$host;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto http; 
    proxy_set_header X-Real-IP \$remote_addr;

    location / {
        proxy_pass http://127.0.0.1:$ODOO_PORT;
    }
}
EOF
else
    log_info "Generando configuración Nginx en modo Dominio (Preparación SSL/HTTP/80)..."
    log_warn "Ejecute Certbot DESPUÉS para obtener certificados y activar HTTPS."
    sudo tee "$CONF_FILE" > /dev/null <<EOF
# --- Bloque 1: Redirección HTTP (Para Certbot) ---
server {
    listen 80;
    server_name $SERVER_NAME;

    # Certbot usará este bloque para validar el dominio
    location / {
        proxy_pass http://127.0.0.1:$ODOO_PORT;
        proxy_set_header Host \$host;
        proxy_set_header X-Forwarded-Proto http;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    }
}

# --- Bloque 2: HTTPS Placeholder (Se activará tras Certbot) ---
# server {
#     listen 443 ssl;
#     server_name $SERVER_NAME;
#
#     ssl_certificate /etc/letsencrypt/live/$SERVER_NAME/fullchain.pem;
#     ssl_certificate_key /etc/letsencrypt/live/$SERVER_NAME/privkey.pem;
#
#     # ... (restante de la configuración proxy profesional) ...
# }
EOF
fi

# 4. Activación y Finalización
log_info "Activando configuración de Nginx..."
sudo rm -f /etc/nginx/sites-enabled/* # Limpia configuraciones antiguas
sudo ln -sf "$CONF_FILE" /etc/nginx/sites-enabled/odoo-proxy || log_error "Fallo al crear enlace simbólico."

log_info "Verificando sintaxis de Nginx..."
sudo nginx -t || log_error "Error de sintaxis. Revisar $CONF_FILE."

log_info "Reiniciando Nginx..."
sudo systemctl restart nginx || log_error "Fallo al reiniciar Nginx."

log_info "¡Configuración de Nginx completada!"
if [ "$MODE" == "DOMAIN" ]; then
    log_info "Próximo paso: Instalar Certbot/SSL."
    log_info "Ejecute: sudo apt install -y certbot python3-certbot-nginx"
    log_info "Ejecute: sudo certbot --nginx -d $SERVER_NAME"
fi