# Odoo 17.0: Script de Instalación de Producción (Fixes Integrados)

## 🎯 Objetivo

Este script Bash (`install-odoo17-prod.sh`) fue desarrollado para automatizar, estabilizar y optimizar la instalación de Odoo 17.0 en entornos de producción basados en Debian (Bookworm) o Ubuntu (Jammy).

Resuelve los errores más comunes encontrados en despliegues básicos y proporciona una base segura y lista para ser utilizada con un proxy inverso (Nginx).

## ✨ Características Clave del Script

| Característica | Beneficio para el Desarrollador | Problema Resuelto (Debugging) |
| :--- | :--- | :--- |
| **Idempotencia** | Permite re-ejecutar el script para reparaciones o verificaciones sin causar duplicidades o fallos de configuración. | `configparser.DuplicateOptionError`. |
| **Fix de `pypdf`** | Soluciona la dependencia faltante al forzar la instalación de `pypdf` en el entorno virtual. | `ImportError: pypdf implementation not found` (falla de servicio). |
| **Tuning de Rendimiento** | Genera una configuración (`odoo.conf`) optimizada para servidores con 1vCPU y 1GB de RAM, usando `workers = 2` y límites de memoria estrictos. | Inestabilidad y agotamiento de memoria en entornos de bajos recursos. |
| **Seguridad** | Crea un usuario de sistema dedicado (`odoo`) con un shell desactivado (`/bin/false`) y gestiona todos los permisos. | Minimiza el riesgo de un ataque si el servicio Odoo es comprometido. |
| **Portabilidad** | Detecta la distribución de Linux automáticamente para instalar la versión correcta de PostgreSQL y WKHTMLTOPDF. | Errores de versiones de dependencias entre Debian y Ubuntu. |

## 🚀 Uso e Implementación

1.  **Descarga y Permisos:**
    ```bash
    chmod +x install-odoo17-prod.sh
    ```

2.  **Ejecución:**
    ```bash
    sudo ./install-odoo17-prod.sh
    ```

3.  **Verificación de Estado:**
    ```bash
    sudo systemctl status odoo
    ```
    (El servicio debe mostrar `Active: active (running)`.)

4.  **Siguiente Paso:** Utilizar el script de Nginx para configurar el proxy inverso en el puerto 80 (HTTP) o 443 (HTTPS).

---

## 🤝 Colaboradores y Agradecimientos

Este proyecto de consolidación de scripts de producción fue altamente enriquecido por la colaboración y las ideas de la comunidad:

* **Ing. Michel A. Ubaldo Utcani**: Por la iniciativa de mejorar el script inicial de instalación, lo que llevó a la creación de esta versión robusta, estable e idempotente, resolviendo problemas críticos de dependencias y optimización.