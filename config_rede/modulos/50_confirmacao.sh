#!/usr/bin/env bash
#
# Módulo 50 - Confirmação
# Mostra a configuração que vai ser aplicada, pede confirmação (exceto com -y)
# e guarda no log a configuração que existia antes da alteração.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Configuração a aplicar"

mostrar_config_prevista() {
    linha_resumo "Interface" "$INTERFACE"
    linha_resumo "Endereço IPv4" "$IP/$PREFIXO"
    linha_resumo "Máscara de rede" "$(int_para_ip "$NET_MASC")"
    linha_resumo "Rede / Broadcast" "$(int_para_ip "$NET_REDE") / $(int_para_ip "$NET_BCAST")"
    linha_resumo "Gateway" "$GATEWAY"
    linha_resumo "DNS" "$DNS1, $DNS2"
    linha_resumo "Método" "$METODO - $("${METODO}_descricao")"
    echo
}

# Avisa se a sessão SSH atual passa pela interface que vai ser alterada
avisar_sessao_ssh() {
    local ip_ssh
    [[ -n ${SSH_CONNECTION:-} ]] || return 0
    ip_ssh=$(awk '{print $3}' <<< "$SSH_CONNECTION")
    if grep -qF "inet $ip_ssh/" <<< "$(ip -4 -o addr show dev "$INTERFACE")"; then
        msg_aviso "Está ligado por SSH através de $INTERFACE ($ip_ssh). Se o IP mudar, a sessão vai cair."
    fi
    return 0
}

guardar_config_anterior() {
    registar INFO "Configuração anterior de $INTERFACE:"
    registar_saida "$(ip -4 addr show dev "$INTERFACE" 2>&1)"
    registar_saida "$(ip -4 route show default 2>&1)"
    registar_saida "$(grep -E '^nameserver' /etc/resolv.conf 2>/dev/null)"
    msg_info "Configuração anterior guardada no registo para referência."
}

modulo_executar() {
    mostrar_config_prevista
    avisar_sessao_ssh

    if (( CONFIRMAR == 1 )); then
        if ! pergunta_sim_nao "Aplicar esta configuração?"; then
            msg_aviso "Operação cancelada pelo utilizador. Nenhuma alteração foi feita."
            terminar 0
        fi
    else
        msg_info "Confirmação dispensada (opção -y)."
    fi

    guardar_config_anterior
    return 0
}
