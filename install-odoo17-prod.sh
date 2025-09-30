#!/bin/bash
# ================================================================================================================
# Script de Instalación FINAL y PROFESIONAL de Odoo 17.0
# Corrige: Fallo de pypdf gevent==22.10.2 greenlet==2.0.2, Configuración Duplicada (idempotente), Dependencias OS.
# ================================================================================================================

# Variables
ODOO_USER="odoo"
ODOO_HOME="/opt/$ODOO_USER"
ODOO_VERSION="17.0"
ODOO_REPO="https://github.com/odoo/odoo"
PG_VERSION="" # Se define en la detección de OS
WKHTMLTOPDF_URL="" # Se define en la detección de OS
WKHTMLTOPDF_VERSION="" # Se define en la detección de OS
PYTHON_BIN="$ODOO_HOME/venv/bin/python3"
PIP_BIN="$ODOO_HOME/venv/bin/pip3"

# Funciones de Logging
log_info() { echo -e "\033[0;32m[INFO] $1\033[0m"; }
log_warn() { echo -e "\033[0;33m[WARN] $1\033[0m"; }
log_error() { echo -e "\033[0;31m[ERROR] $1\033[0m"; exit 1; }

# 1. Detección de Distribución y Variables (Portabilidad)
log_info "Detectando la versión del sistema operativo..."
if grep -q "VERSION_CODENAME=bookworm" /etc/os-release; then
    PG_VERSION="15"
    WKHTMLTOPDF_URL="https://github.com/wkhtmltopdf/packaging/releases/download/0.12.6.1-3/wkhtmltox_0.12.6.1-3.bookworm_amd64.deb"
    WKHTMLTOPDF_VERSION="wkhtmltox_0.12.6.1-3.bookworm_amd64.deb"
elif grep -q "VERSION_CODENAME=jammy" /etc/os-release; then
    PG_VERSION="14"
    WKHTMLTOPDF_URL="https://github.com/wkhtmltopdf/packaging/releases/download/0.12.6.1-2/wkhtmltox_0.12.6.1-2.jammy_amd64.deb"
    WKHTMLTOPDF_VERSION="wkhtmltox_0.12.6.1-2.jammy_amd64.deb"
else
    log_error "Distribución no soportada. Saliendo..."
fi

# 2. Creación de Usuario y Directorios
if ! id "$ODOO_USER" &>/dev/null; then
    log_info "Creando el usuario del sistema '$ODOO_USER'..."
    # Se usa --shell /bin/false para prevenir el login
    sudo adduser --system --shell /bin/false --home "$ODOO_HOME" --gecos "Odoo ERP Server" "$ODOO_USER" || log_error "Fallo al crear el usuario."
fi

log_info "Creando directorios esenciales y ajustando permisos..."
sudo mkdir -p "$ODOO_HOME/odoo"
sudo mkdir -p "$ODOO_HOME/custom-addons" # Para módulos de terceros
sudo mkdir -p /var/log/"$ODOO_USER"
sudo mkdir -p /etc/"$ODOO_USER"
sudo chown -R "$ODOO_USER":"$ODOO_USER" "$ODOO_HOME"
sudo chown -R "$ODOO_USER":"$ODOO_USER" /var/log/"$ODOO_USER"

# 3. Instalación de Dependencias de Sistema (Incluye PostgreSQL y Herramientas)
DEPENDENCIES=(
    git python3 python3-pip python3-dev python3-venv build-essential
    libxml2-dev libxslt1-dev libevent-dev libsasl2-dev libldap2-dev
    libssl-dev libpq-dev libjpeg-dev libpng-dev zlib1g-dev
    postgresql postgresql-server-dev-$PG_VERSION # Versión PG según OS
)
log_info "Instalando dependencias de sistema (se omiten si ya están instaladas)..."
sudo apt update
sudo apt install -y "${DEPENDENCIES[@]}" || log_error "Fallo al instalar dependencias de sistema."

# 4. Instalación de WKHTMLTOPDF
WKHTMLTOPDF_PATH="/usr/local/bin/wkhtmltopdf"
if [ ! -f "$WKHTMLTOPDF_PATH" ]; then
    log_info "Instalando wkhtmltopdf (Necesario para PDFs y Reportes)..."
    WKHTMLTOPDF_TMP_DIR=$(mktemp -d)
    cd "$WKHTMLTOPDF_TMP_DIR"
    sudo wget -q "$WKHTMLTOPDF_URL"
    sudo dpkg -i "$WKHTMLTOPDF_VERSION" || sudo apt install -f -y # Instala y resuelve dependencias
    # Crear enlace simbólico para que Odoo lo encuentre en la ruta estándar
    sudo ln -sf /usr/bin/wkhtmltopdf "$WKHTMLTOPDF_PATH"
    sudo ln -sf /usr/bin/wkhtmltoimage /usr/local/bin/wkhtmltoimage
    cd - > /dev/null
    sudo rm -rf "$WKHTMLTOPDF_TMP_DIR"
fi

# 5. Configuración de PostgreSQL
log_info "Configurando PostgreSQL y creando usuario '$ODOO_USER'..."
# 5.1 Crear el usuario de DB si no existe (idempotente)
if ! sudo su - postgres -c "psql -tAc \"SELECT 1 FROM pg_roles WHERE rolname='$ODOO_USER'\"" | grep -q 1; then
    sudo su - postgres -c "createuser -s $ODOO_USER" || log_error "Fallo al crear el usuario de PostgreSQL."
fi

# 6. Clonación de Odoo y Entorno Virtual
log_info "Clonando el repositorio de Odoo $ODOO_VERSION..."
if [ ! -d "$ODOO_HOME/odoo/.git" ]; then
    sudo git clone --depth 1 --branch "$ODOO_VERSION" "$ODOO_REPO" "$ODOO_HOME/odoo" || log_error "Fallo al clonar el repositorio."
    sudo chown -R "$ODOO_USER":"$ODOO_USER" "$ODOO_HOME/odoo"
fi

log_info "Creando y activando el entorno virtual (venv)..."
if [ ! -d "$ODOO_HOME/venv" ]; then
    sudo python3 -m venv "$ODOO_HOME/venv" || log_error "Fallo al crear el entorno virtual."
fi

log_info "Instalando dependencias de Python..."
sudo su - "$ODOO_USER" -c "$PIP_BIN install -r $ODOO_HOME/odoo/requirements.txt" || log_error "Fallo al instalar las dependencias de Python."

# === CORRECCIÓN DE ERRORES CRÍTICOS (pypdf, gevent) ===
log_info "Instalando dependencias críticas (pypdf, gevent, greenlet) para estabilidad..."
# Soluciona 'ImportError: pypdf implementation not found' y conflictos de concurrencia.
sudo su - "$ODOO_USER" -c "$PIP_BIN install pypdf gevent==22.10.2 greenlet==2.0.2" || log_error "Fallo al instalar las dependencias corregidas."
# ========================================================

# 7. Generación del Archivo de Configuración (Idempotente)
log_info "Generando el archivo de configuración limpio y profesional..."
sudo mkdir -p /etc/odoo
sudo tee /etc/odoo/odoo.conf > /dev/null <<EOF
[options]
; Esta es la configuración por defecto, segura e idempotente
admin_passwd = admin_master_password ; CAMBIAR INMEDIATAMENTE
db_host = False
db_port = False
db_user = $ODOO_USER
db_password = False
addons_path = $ODOO_HOME/odoo/addons,$ODOO_HOME/custom-addons
logfile = /var/log/odoo/odoo-server.log

; Configuración de rendimiento (Adaptada a 1vCPU, 1GB RAM)
; 1 worker por cada CPU + 1, con un mínimo de 2. 1vCPU -> 2 workers.
workers = 2
limit_memory_hard = 805306368 ; 768MB (de 1GB total, dejando espacio para OS/Postgres)
limit_memory_soft = 644245094 ; 614MB
max_cron_threads = 1
EOF
sudo chown "$ODOO_USER":"$ODOO_USER" /etc/odoo/odoo.conf
sudo chmod 640 /etc/odoo/odoo.conf

# 8. Creación del Servicio Systemd
log_info "Creando el servicio systemd para la gestión automática..."
sudo tee /etc/systemd/system/odoo.service > /dev/null <<EOF
[Unit]
Description=Odoo Server
Requires=postgresql.service
After=network.target postgresql.service

[Service]
Type=simple
SyslogIdentifier=odoo
User=$ODOO_USER
Group=$ODOO_USER
ExecStart=$PYTHON_BIN $ODOO_HOME/odoo/odoo-bin -c /etc/odoo/odoo.conf
StandardOutput=journal
StandardError=journal
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# 9. Finalización y Puesta en Marcha
log_info "Habilitando e iniciando el servicio Odoo..."
sudo systemctl daemon-reload
sudo systemctl enable odoo || log_error "Fallo al habilitar el servicio Odoo."
sudo systemctl restart odoo || log_error "Fallo al iniciar el servicio Odoo."
log_info "¡Instalación de Odoo 17.0 COMPLETADA! El servicio está corriendo en el puerto 8069."
log_info "Verifique el estado con: sudo systemctl status odoo"