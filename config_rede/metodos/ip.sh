#!/usr/bin/env bash
#
# metodos/ip.sh - Configuração direta com o iproute2 (comando ip)
# A configuração é aplicada de imediato, mas perde-se ao reiniciar a máquina.
# Os DNS são definidos no systemd-resolved (se estiver ativo) ou em /etc/resolv.conf.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

DNS_MODO=""     # onde foram configurados os DNS

ip_disponivel() {
    command -v ip &>/dev/null
}

ip_avisos() {
    if declare -F nmcli_disponivel >/dev/null && nmcli_disponivel; then
        msg_aviso "O NetworkManager gere $INTERFACE: alterações feitas com 'ip' podem ser substituídas por ele."
    fi
    return 0
}

ip_descricao() {
    local texto="iproute2, temporária (perde-se ao reiniciar)"
    [[ -n $DNS_MODO ]] && texto+="; DNS em $DNS_MODO"
    echo "$texto"
}

ip_configurar_dns() {
    local copia

    if command -v resolvectl &>/dev/null && systemctl is-active --quiet systemd-resolved 2>/dev/null; then
        DNS_MODO="systemd-resolved"
        executar "Servidores DNS definidos em $INTERFACE ($DNS1 e $DNS2)" \
            resolvectl dns "$INTERFACE" "$DNS1" "$DNS2" || return 1
        executar "$INTERFACE definida como ligação DNS por omissão" \
            resolvectl domain "$INTERFACE" "~." || return 1
        return 0
    fi

    DNS_MODO="/etc/resolv.conf"
    if [[ -e /etc/resolv.conf ]]; then
        copia="/etc/resolv.conf.bak.$(date '+%Y%m%d%H%M%S')"
        if cp -L /etc/resolv.conf "$copia" 2>/dev/null; then
            msg_info "Cópia de segurança do resolv.conf criada: $copia"
        else
            msg_aviso "Não foi possível criar a cópia de segurança de /etc/resolv.conf."
        fi
    fi
    # Se for uma ligação simbólica (ex.: gerida por outro serviço), é substituída por um ficheiro normal
    [[ -L /etc/resolv.conf ]] && rm -f /etc/resolv.conf

    registar CMD "escrever /etc/resolv.conf (nameserver $DNS1, nameserver $DNS2)"
    if printf '# Gerado por %s em %s\nnameserver %s\nnameserver %s\n' \
            "$SCRIPT_NOME" "$(date '+%Y-%m-%d %H:%M:%S')" "$DNS1" "$DNS2" > /etc/resolv.conf 2>/dev/null; then
        msg_ok "Servidores DNS definidos em /etc/resolv.conf ($DNS1 e $DNS2)"
    else
        msg_erro "Não foi possível escrever em /etc/resolv.conf."
        return 1
    fi
}

ip_aplicar() {
    executar "Interface $INTERFACE ativada" \
        ip link set dev "$INTERFACE" up || return 1
    executar "Endereços IPv4 anteriores removidos de $INTERFACE" \
        ip -4 addr flush dev "$INTERFACE" || return 1
    executar "Endereço $IP/$PREFIXO atribuído a $INTERFACE" \
        ip -4 addr add "$IP/$PREFIXO" dev "$INTERFACE" || return 1
    executar "Gateway por omissão definido ($GATEWAY via $INTERFACE)" \
        ip -4 route replace default via "$GATEWAY" dev "$INTERFACE" || return 1
    ip_configurar_dns || return 1
}
