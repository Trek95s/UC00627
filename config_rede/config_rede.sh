#!/usr/bin/env bash
#
# config_rede.sh - Script principal da automação da configuração de rede IPv4
#
# Autor: Tiago André dos Santos Simões
#
# Este script não configura nada diretamente. Ele:
#   1. carrega as definições (config_rede.conf);
#   2. carrega as funções comuns (pasta lib/);
#   3. lê as opções da linha de comandos;
#   4. executa, por ordem numérica, todos os módulos da pasta modulos/.
#
# Os métodos de configuração (NetworkManager, iproute2, ...) estão na pasta
# metodos/ e são escolhidos pelo módulo 40_metodo.sh.
#
# Para acrescentar uma etapa nova basta criar um ficheiro em modulos/ e, para
# um método novo, um ficheiro em metodos/ (ver README.md).
#
# Utilização:
#   sudo ./config_rede.sh          (modo interativo)
#   sudo ./config_rede.sh -h       (ajuda e lista de opções)
#

set -uo pipefail

# ---------------------------------------------------------------------------
# Pastas e ficheiros do projeto
# ---------------------------------------------------------------------------
SCRIPT_NOME=$(basename "$0")
SCRIPT_DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
DIR_LIB="$SCRIPT_DIR/lib"
DIR_MODULOS="$SCRIPT_DIR/modulos"
DIR_METODOS="$SCRIPT_DIR/metodos"
FICHEIRO_CONF="$SCRIPT_DIR/config_rede.conf"

# ---------------------------------------------------------------------------
# Dados partilhados por todos os módulos
# ---------------------------------------------------------------------------
INTERFACE=""        # interface escolhida
IP=""               # endereço IPv4
PREFIXO=""          # prefixo da rede (ex.: 24)
GATEWAY=""          # gateway por omissão
DNS1=""             # servidor DNS primário
DNS2=""             # servidor DNS secundário
METODO="auto"       # "auto" ou o nome de um ficheiro da pasta metodos/
CONFIRMAR=1         # 0 = aplicar sem pedir confirmação (opção -y)
INTERFACES=()       # interfaces encontradas no sistema
NET_MASC=0          # máscara, rede e broadcast em formato numérico
NET_REDE=0
NET_BCAST=0
TESTES_OK=0         # resultados dos testes de conectividade
TESTES_FALHA=0
RESULTADOS=()
MODULO_DESCRICAO="" # título do módulo em execução

# ---------------------------------------------------------------------------
# Carregamento das definições e das bibliotecas
# ---------------------------------------------------------------------------
carregar_base() {
    local ficheiro

    if [[ ! -r $FICHEIRO_CONF ]]; then
        echo "Erro: ficheiro de definições não encontrado: $FICHEIRO_CONF" >&2
        exit 1
    fi
    source "$FICHEIRO_CONF"
    [[ -z ${LOG_FILE:-} ]] && LOG_FILE="$SCRIPT_DIR/config_rede.log"

    for ficheiro in "$DIR_LIB"/*.sh; do
        if [[ ! -r $ficheiro ]]; then
            echo "Erro: não foram encontradas as bibliotecas em $DIR_LIB" >&2
            exit 1
        fi
        source "$ficheiro"
    done
}

# Nomes dos métodos existentes na pasta metodos/ (para a ajuda)
listar_metodos() {
    local ficheiro nomes=()
    for ficheiro in "$DIR_METODOS"/*.sh; do
        [[ -e $ficheiro ]] && nomes+=("$(basename "$ficheiro" .sh)")
    done
    echo "${nomes[*]:-nenhum}"
}

# ---------------------------------------------------------------------------
# Ajuda e opções da linha de comandos
# ---------------------------------------------------------------------------
mostrar_ajuda() {
    cat <<EOF
Utilização: sudo ./$SCRIPT_NOME [opções]

Sem opções, o script funciona em modo interativo e pede todos os dados.
Os dados também podem ser passados por parâmetros (os que faltarem são pedidos):

  -i <interface>   Interface a configurar          (ex.: ens33)
  -a <ip>          Endereço IPv4                   (ex.: 192.168.10.50)
  -p <prefixo>     Prefixo da rede, de 1 a 30      (ex.: 24)
  -g <gateway>     Gateway por omissão             (ex.: 192.168.10.1)
  -d <dns>         Servidor DNS primário           (ex.: 1.1.1.1)
  -s <dns>         Servidor DNS secundário         (ex.: 8.8.8.8)
  -m <método>      auto ou um dos métodos instalados (por omissão: auto)
  -y               Aplicar sem pedir confirmação
  -h               Mostrar esta ajuda

Métodos instalados (pasta metodos/): $(listar_metodos)
  auto   escolhe o primeiro método utilizável pela ordem de METODOS_PRIORIDADE
  nmcli  NetworkManager - configuração persistente (mantém-se ao reiniciar)
  ip     iproute2 - configuração imediata (perde-se ao reiniciar)

Exemplo totalmente automático:
  sudo ./$SCRIPT_NOME -i ens33 -a 192.168.10.50 -p 24 -g 192.168.10.1 -d 1.1.1.1 -s 8.8.8.8 -y

Códigos de saída: 0 = sucesso, 1 = erro, 2 = configuração aplicada mas com testes falhados.
Registo de cada execução: $LOG_FILE
EOF
}

ler_parametros() {
    local opcao
    while getopts ":i:a:p:g:d:s:m:yh" opcao; do
        case $opcao in
            i) INTERFACE=$OPTARG ;;
            a) IP=$OPTARG ;;
            p) PREFIXO=$OPTARG ;;
            g) GATEWAY=$OPTARG ;;
            d) DNS1=$OPTARG ;;
            s) DNS2=$OPTARG ;;
            m) METODO=$OPTARG ;;
            y) CONFIRMAR=0 ;;
            h) mostrar_ajuda; exit 0 ;;
            :) echo "Erro: a opção -$OPTARG precisa de um valor. Use -h para ver a ajuda." >&2; exit 1 ;;
            *) echo "Erro: opção inválida -$OPTARG. Use -h para ver a ajuda." >&2; exit 1 ;;
        esac
    done
    shift $(( OPTIND - 1 ))
    if (( $# > 0 )); then
        echo "Erro: argumento inesperado '$1'. Use -h para ver a ajuda." >&2
        exit 1
    fi
    if [[ $METODO != auto && ! -r $DIR_METODOS/$METODO.sh ]]; then
        echo "Erro: o método '$METODO' não existe (disponíveis: auto $(listar_metodos))." >&2
        exit 1
    fi
}

# ---------------------------------------------------------------------------
# Execução dos módulos
# ---------------------------------------------------------------------------
# Cada ficheiro modulos/NN_nome.sh define MODULO_DESCRICAO e a função
# modulo_executar. Os módulos correm pela ordem do número NN.
executar_modulos() {
    local modulos=("$DIR_MODULOS"/[0-9][0-9]_*.sh)
    local total i ficheiro nome

    [[ -e ${modulos[0]} ]] || abortar "Não foi encontrado nenhum módulo em $DIR_MODULOS."
    total=${#modulos[@]}

    for i in "${!modulos[@]}"; do
        ficheiro=${modulos[$i]}
        nome=$(basename "$ficheiro" .sh)

        unset -f modulo_executar
        MODULO_DESCRICAO=$nome
        source "$ficheiro" || abortar "Não foi possível carregar o módulo $nome."
        declare -F modulo_executar >/dev/null || abortar "O módulo $nome não define a função modulo_executar."

        titulo "[$(( i + 1 ))/$total] $MODULO_DESCRICAO"
        registar MODULO "$nome"
        modulo_executar || abortar "O módulo $nome terminou com erro."
    done
}

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------
main() {
    carregar_base
    ler_parametros "$@"
    trap 'printf "\n"; msg_erro "Execução interrompida pelo utilizador (Ctrl+C)."; terminar 130' INT TERM

    printf '%s\n' "${NEGRITO}=================================================================${RESET}"
    printf '%s\n' "${NEGRITO}   Configuração automática de rede IPv4 - $SCRIPT_NOME${RESET}"
    printf '%s\n' "${NEGRITO}=================================================================${RESET}"

    registar INFO "================================================================="
    registar INFO "Início da execução de $SCRIPT_NOME em $HOSTNAME (PID $$)"
    registar INFO "Argumentos: ${*:-(nenhum - modo interativo)}"

    executar_modulos

    if (( TESTES_FALHA == 0 )); then
        terminar 0
    else
        terminar 2
    fi
}

main "$@"
