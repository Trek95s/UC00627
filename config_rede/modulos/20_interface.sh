#!/usr/bin/env bash
#
# Módulo 20 - Identificação da interface
# Lista as interfaces de rede do sistema e pede (ou valida) a interface a configurar.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Identificação da interface"

listar_interfaces() {
    local caminho nome i estado mac ipv4

    INTERFACES=()
    for caminho in /sys/class/net/*; do
        nome=${caminho##*/}
        [[ $nome == lo ]] && continue
        INTERFACES+=("$nome")
    done
    (( ${#INTERFACES[@]} > 0 )) || abortar "Não foi encontrada nenhuma interface de rede (além de lo)."

    printf '  %-3s %-16s %-9s %-18s %s\n' "#" "INTERFACE" "ESTADO" "MAC" "IPv4 ATUAL"
    for i in "${!INTERFACES[@]}"; do
        nome=${INTERFACES[$i]}
        estado=$(< "/sys/class/net/$nome/operstate")
        estado=${estado^^}
        mac=$(< "/sys/class/net/$nome/address")
        ipv4=$(ip -4 -o addr show dev "$nome" 2>/dev/null | awk '{print $4}' | paste -sd ' ' -)
        printf '  %-3s %-16s %-9s %-18s %s\n' "$(( i + 1 ))" "$nome" "$estado" "$mac" "${ipv4:--}"
        registar INFO "Interface $nome | estado=$estado | mac=$mac | ipv4=${ipv4:--}"
    done
    echo
}

# Permite escolher a interface pelo número da lista
numero_para_interface() {
    local valor=$1
    if [[ $valor =~ ^[0-9]+$ ]] && (( 10#$valor >= 1 && 10#$valor <= ${#INTERFACES[@]} )); then
        echo "${INTERFACES[10#$valor - 1]}"
    else
        echo "$valor"
    fi
}

modulo_executar() {
    listar_interfaces
    [[ -z $INTERFACE ]] && echo "  Escolha a interface pelo nome (ex.: ${INTERFACES[0]}) ou pelo número (#)."
    obter_parametro INTERFACE "Interface a configurar" "" validar_interface numero_para_interface
    msg_ok "Interface selecionada: $INTERFACE"
    return 0
}
