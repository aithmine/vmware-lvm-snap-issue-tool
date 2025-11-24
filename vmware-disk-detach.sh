# Versión 1.0 - Creación del script base para desatar discos en VMs.
# Autor: adilait
#
# Funcionalidad:
# - Configuración inicial de variables de entorno para govc.
# - Listado de VMs disponibles.
# - Listado de discos conectados a la VM seleccionada.
# - Opción interactiva para desatar discos de la VM.
#
# Modificaciones añadidas:
# 1. Añadido el ciclo interactivo para seleccionar discos a desatar.
# 2. Añadida la opción para salir del script.
# 3. Validación de discos antes de desatar.
# 4. Mensajes descriptivos para mejorar la experiencia del usuario.

#!/bin/bash

# ==========================
# Configuración de GOVC
# ==========================

# Pedir VCENTER
read -p "Introduce la URL del center: " GOVC_URL

# Pedir usuario
read -p "Introduce el usuario: " GOVC_USERNAME

# Pedir password (oculto)
read -s -p "Introduce la contraseña: " GOVC_PASSWORD
echo ""

# URL del vCenter
export GOVC_URL
export GOVC_USERNAME
export GOVC_PASSWORD
export GOVC_INSECURE=1

# ==========================
# Función: Listar discos con ruta completa del VMDK
# ==========================
listar_discos_con_ruta() {
    vm_name="$1"

    mapfile -t DISKS < <(govc device.ls -vm "$vm_name" | grep "VirtualDisk" | awk '{print $1}')

    DISK_IDS=()
    DISK_PATHS=()

    for disk in "${DISKS[@]}"; do
        vmdk=$(govc device.info -vm "$vm_name" "$disk" | grep "File:" | awk '{ $1=""; print substr($0,2) }')
        DISK_IDS+=("$disk")
        DISK_PATHS+=("$vmdk")
    done
}

# Función para mostrar discos con índice
mostrar_discos() {
    echo ""
    echo "📂 Discos disponibles para desatachar:"
    echo "---------------------------------------------------------"
    for i in "${!DISK_IDS[@]}"; do
        echo "$((i+1))) ${DISK_IDS[$i]} → ${DISK_PATHS[$i]}"
    done
    echo "---------------------------------------------------------"
}

# Función: Desatachar disco
desatachar_disco() {
    vm_name="$1"
    disk_id="$2"

    echo ""
    echo "➡ Desatachando disco $disk_id ..."
    govc device.remove -vm "$vm_name" "$disk_id"

    if [[ $? -eq 0 ]]; then
        echo "✅ Disco $disk_id desatachado correctamente."
    else
        echo "❌ Error al desatachar el disco."
    fi
}

# ==========================
# Selección de VM
# ==========================
echo ""
echo "📌 Listando las VMs del vCenter..."
mapfile -t VMS < <(govc find / -type m)

echo "Selecciona una VM:"
select vm in "${VMS[@]}"; do
    if [[ -n "$vm" ]]; then
        VM_SELECTED="$vm"
        echo "✔ VM seleccionada: $VM_SELECTED"
        break
    else
        echo "Opción inválida."
    fi
done

# ==========================
# Bucle interactivo
# ==========================
while true; do
    listar_discos_con_ruta "$VM_SELECTED"

    if [[ ${#DISK_IDS[@]} -eq 0 ]]; then
        echo "✅ No quedan discos para desatachar. Saliendo..."
        break
    fi

    mostrar_discos
    read -p "Introduce el número del disco a desatachar (o 'actualizar' o 'salir'): " opt

    case "$opt" in
        salir)
            echo "👋 Saliendo..."
            break
            ;;
        actualizar)
            echo "🔄 Lista de discos actualizada."
            continue
            ;;
        *)
            if ! [[ "$opt" =~ ^[0-9]+$ ]]; then
                echo "❌ Entrada inválida, introduce un número, 'actualizar' o 'salir'."
                continue
            fi
            index=$((opt-1))
            if [[ $index -ge 0 && $index -lt ${#DISK_IDS[@]} ]]; then
                desatachar_disco "$VM_SELECTED" "${DISK_IDS[$index]}"
            else
                echo "❌ Número fuera de rango."
            fi
            ;;
    esac
done
