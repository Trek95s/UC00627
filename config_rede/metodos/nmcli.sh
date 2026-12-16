#!/usr/bin/env bash
#
# metodos/nmcli.sh - Configuração com o NetworkManager (nmcli)
# A configuração fica guardada no perfil da interface e mantém-se ao reiniciar.
# É o método usado por omissão em CentOS/RHEL/Rocky e Ubuntu Desktop.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

PERFIL_NM=""    # perfil do NetworkManager usado na interface

# Disponível se o NetworkManager estiver a correr e gerir a interface escolhida
nmcli_disponivel() {
    local estado
    command -v nmcli &>/dev/null || return 1
    [[ $(nmcli -t -f RUNNING general 2>/dev/null) == running ]] || return 1
    estado=$(nmcli -g GENERAL.STATE device show "$INTERFACE" 2>/dev/null)
    [[ -n $estado && $estado != *unmanaged* ]]
}

nmcli_descricao() {
    if [[ -n $PERFIL_NM ]]; then
        echo "NetworkManager, persistente (perfil '$PERFIL_NM')"
    else
        echo "NetworkManager, persistente"
    fi
}

# Altera o perfil ativo da interface (ou cria "rede-<interface>") e reativa-o
nmcli_aplicar() {
    local perfil

    executar "Interface $INTERFACE ativada" ip link set dev "$INTERFACE" up || return 1

    perfil=$(nmcli -g GENERAL.CONNECTION device show "$INTERFACE" 2>/dev/null)
    if [[ -z $perfil || $perfil == "--" ]]; then
        perfil="rede-$INTERFACE"
        if ! nmcli connection show "$perfil" &>/dev/null; then
            executar "Perfil '$perfil' criado no NetworkManager" \
                nmcli connection add type ethernet ifname "$INTERFACE" con-name "$perfil" || return 1
        fi
    fi
    PERFIL_NM=$perfil
    msg_info "Perfil do NetworkManager utilizado: $perfil"

    executar "Endereço $IP/$PREFIXO definido (IPv4 estático)" \
        nmcli connection modify "$perfil" ipv4.method manual ipv4.addresses "$IP/$PREFIXO" || return 1
    executar "Gateway por omissão definido ($GATEWAY)" \
        nmcli connection modify "$perfil" ipv4.gateway "$GATEWAY" || return 1
    executar "Servidores DNS definidos ($DNS1 e $DNS2)" \
        nmcli connection modify "$perfil" ipv4.dns "$DNS1 $DNS2" ipv4.ignore-auto-dns yes || return 1
    executar "Ativação automática do perfil no arranque" \
        nmcli connection modify "$perfil" connection.autoconnect yes || return 1
    executar "Perfil '$perfil' reativado em $INTERFACE (configuração aplicada)" \
        nmcli connection up "$perfil" ifname "$INTERFACE" || return 1
}
