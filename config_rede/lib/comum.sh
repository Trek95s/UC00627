#!/usr/bin/env bash
#
# lib/comum.sh - Cores, mensagens no ecrã, registo (log) e execução de comandos
#
[[ ${BASH_SOURCE[0]} == "$0" ]] && { echo "Este ficheiro faz parte do config_rede.sh e não se executa sozinho. Use: sudo ./config_rede.sh" >&2; exit 1; }

# Cores apenas quando a saída é um terminal (o ficheiro de log fica sem códigos)
if [[ -t 1 ]]; then
    VERDE=$'\e[1;32m'; VERMELHO=$'\e[1;31m'; AMARELO=$'\e[1;33m'
    AZUL=$'\e[1;34m'; NEGRITO=$'\e[1m'; RESET=$'\e[0m'
else
    VERDE=""; VERMELHO=""; AMARELO=""; AZUL=""; NEGRITO=""; RESET=""
fi

# Escreve uma linha com data/hora e nível no ficheiro de log
registar() {
    local nivel=$1
    shift
    printf '%s [%-6s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$nivel" "$*" >> "$LOG_FILE" 2>/dev/null
}

# Regista no log uma saída de várias linhas (ex.: resultado de um comando)
registar_saida() {
    local linha
    [[ -z $1 ]] && return 0
    while IFS= read -r linha; do
        registar SAIDA "    $linha"
    done <<< "$1"
}

msg_info()  { printf '%s[INFO]%s  %s\n' "$AZUL" "$RESET" "$*";          registar INFO "$*"; }
msg_ok()    { printf '%s[ OK ]%s  %s\n' "$VERDE" "$RESET" "$*";         registar OK "$*"; }
msg_aviso() { printf '%s[AVISO]%s %s\n' "$AMARELO" "$RESET" "$*";       registar AVISO "$*"; }
msg_erro()  { printf '%s[ERRO]%s  %s\n' "$VERMELHO" "$RESET" "$*" >&2;  registar ERRO "$*"; }

titulo() {
    printf '\n%s=== %s ===%s\n' "$NEGRITO" "$*" "$RESET"
    registar INFO "----- $* -----"
}

# Linha "rótulo: valor" alinhada. Os carateres acentuados ocupam 2 bytes em
# UTF-8, por isso os bytes de continuação são retirados antes de medir o texto.
linha_resumo() {
    local rotulo="$1:" espacos visivel LC_ALL=C
    visivel=${rotulo//[$'\x80'-$'\xbf']/}
    espacos=$(( 22 - ${#visivel} ))
    (( espacos < 1 )) && espacos=1
    printf '  %s%*s%s\n' "$rotulo" "$espacos" "" "$2"
    registar RESUMO "$1: $2"
}

terminar() {
    registar INFO "Fim da execução (código de saída $1)."
    exit "$1"
}

abortar() {
    msg_erro "$*"
    terminar 1
}

# Executa um comando, regista-o no log e mostra sucesso ou erro.
# Uso: executar "descrição" comando argumentos...
executar() {
    local descricao=$1
    shift
    local saida rc
    registar CMD "$*"
    saida=$("$@" 2>&1)
    rc=$?
    registar_saida "$saida"
    if (( rc == 0 )); then
        msg_ok "$descricao"
    else
        msg_erro "$descricao - falhou (código $rc): ${saida:-sem detalhes}"
    fi
    return "$rc"
}
