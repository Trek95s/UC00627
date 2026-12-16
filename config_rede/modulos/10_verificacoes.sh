#!/usr/bin/env bash
#
# Módulo 10 - Verificações iniciais
# Confirma que o script corre com privilégios de root e que as ferramentas
# necessárias estão instaladas.
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

MODULO_DESCRICAO="Verificações iniciais"

verificar_root() {
    if (( EUID != 0 )); then
        msg_erro "Este script tem de ser executado com privilégios administrativos (root)."
        echo "        Execute novamente com: sudo ./$SCRIPT_NOME" >&2
        terminar 1
    fi
    msg_ok "Privilégios administrativos confirmados (executado por ${SUDO_USER:-root})."
}

verificar_dependencias() {
    local comando necessarios=(ip ping awk grep timeout getent) em_falta=()
    for comando in "${necessarios[@]}"; do
        command -v "$comando" &>/dev/null || em_falta+=("$comando")
    done
    if (( ${#em_falta[@]} > 0 )); then
        abortar "Comandos necessários não encontrados: ${em_falta[*]}"
    fi
    msg_ok "Ferramentas necessárias disponíveis (${necessarios[*]})."
}

modulo_executar() {
    verificar_root
    verificar_dependencias
    return 0
}
