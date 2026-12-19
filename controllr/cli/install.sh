#!/bin/sh
# Instala o comando controllr, a linha de comando do Controllr, sem baixar o repositório inteiro.
#
#     curl -fsSL https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.sh | sh
#
# Com as respostas na linha de comando, para instalar ou atualizar sem perguntas:
#
#     curl -fsSL https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.sh | sh -s -- --api https://controllr.seuprovedor.com.br:8443 --mcp
#
# Rodar de novo atualiza o comando e a especificação da API.
# --no-mcp não oferece o Claude Code, e --uninstall remove o comando, o link e o servidor MCP.
# Os arquivos ficam em ~/.local/share/brbyte/controllr, com um link em ~/.local/bin.
# As configurações que o comando salva ficam em ~/.config/controllr e não são removidas.
set -eu

product=controllr
label='Controllr'
base=https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli
guide=https://github.com/BrByte/docs/blob/main/controllr/docs/linha-de-comando.md
dir=${XDG_DATA_HOME:-$HOME/.local/share}/brbyte/$product
bin=$HOME/.local/bin
command=$dir/$product
link=$bin/$product

if [ -t 2 ]; then
  cyan=$(printf '\033[36m') yellow=$(printf '\033[33m') red=$(printf '\033[31m') green=$(printf '\033[32m') reset=$(printf '\033[0m')
else
  cyan='' yellow='' red='' green='' reset=''
fi
step() { printf '%s-> %s%s\n' "$cyan" "$*" "$reset" >&2; }
warn() { printf '%sAviso: %s%s\n' "$yellow" "$*" "$reset" >&2; }
die() { printf '\n%sErro: %s%s\n' "$red" "$*" "$reset" >&2; exit 1; }

# Piped into sh, the script's stdin is the script itself: answers come from the terminal, when there is one.
answer=
ask() {
  answer=
  (: </dev/tty) 2>/dev/null || return 1
  printf '%s ' "$1" >/dev/tty
  IFS= read -r answer </dev/tty || answer=
  return 0
}

api='' mcp='' uninstall=''
while [ $# -gt 0 ]; do
  case $1 in
    --api) [ $# -ge 2 ] || die "--api precisa do endereço"; api=$2; shift 2 ;;
    --api=*) api=${1#*=}; shift ;;
    --mcp) mcp=yes; shift ;;
    --no-mcp) mcp=no; shift ;;
    --uninstall) uninstall=1; shift ;;
    -h | --help)
      cat <<EOF
Instala o comando $product, a linha de comando do $label.

  --api URL     o endereço do $label, como https://$product.seuprovedor.com.br:8443
  --mcp         adiciona o $product ao Claude Code como servidor MCP, sem perguntar
  --no-mcp      não oferece o Claude Code
  --uninstall   remove o comando, o link e o servidor MCP; as configurações salvas ficam

Guia: $guide
EOF
      exit 0
      ;;
    *) die "opção desconhecida: $1" ;;
  esac
done

# Git Bash and Cygwin make a copy where a link is asked for, and the copy cannot find the files next to the original.
case $(uname -s) in
  MINGW* | MSYS* | CYGWIN*) die "no Windows, use o instalador do PowerShell: irm $base/install.ps1 | iex" ;;
esac

fetch() {
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 -o "$2" "$1"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$2" "$1"
  else
    die "é preciso o curl ou o wget para baixar os arquivos"
  fi
}

# Whether version $1 (x.y.z) is at least $2.
at_least() {
  printf '%s\n%s\n' "$2" "$1" | awk -F. '
    NR == 1 { for (i = 1; i <= 3; i++) want[i] = $i + 0; next }
    { for (i = 1; i <= 3; i++) { have = $i + 0; if (have > want[i]) exit 0; if (have < want[i]) exit 1 } exit 0 }'
}

# Claude Code's server named after the product: "ours" when it runs this folder's command, "other", or nothing.
mcp_entry() {
  command -v claude >/dev/null 2>&1 || return 0
  out=$(claude mcp get "$product" 2>/dev/null) || return 0
  case $out in
    *"$command"*) echo ours ;;
    *) echo other ;;
  esac
}

if [ -n "$uninstall" ]; then
  if [ "$(mcp_entry)" = ours ]; then
    step "Removendo o servidor MCP $product do Claude Code"
    claude mcp remove "$product" --scope user >/dev/null 2>&1 || warn "o Claude Code não removeu o servidor MCP $product"
  fi
  # -ef compares the files, so the link goes however its target was spelled.
  if [ -L "$link" ] && [ "$link" -ef "$command" ]; then
    step "Apagando o link $link"
    rm -f -- "$link"
  fi
  if [ -d "$dir" ]; then
    step "Apagando $dir"
    rm -rf -- "$dir"
  fi
  printf '\nO %s foi removido. As configurações salvas continuam em %s.\n' "$product" "${XDG_CONFIG_HOME:-$HOME/.config}/$product"
  exit 0
fi

step "Conferindo o Node.js"
command -v node >/dev/null 2>&1 || die "o $product precisa do Node.js 22 ou mais recente. Instale-o de https://nodejs.org e rode este instalador de novo."
node_version=$(node --version 2>/dev/null || true)
major=${node_version#v}
major=${major%%.*}
case $major in '' | *[!0-9]*) major=0 ;; esac
[ "$major" -ge 22 ] || die "o $product precisa do Node.js 22 ou mais recente, e este computador tem o $node_version. Atualize-o em https://nodejs.org e rode este instalador de novo."

step "Baixando o $product para $dir"
tmp=$(mktemp -d 2>/dev/null || mktemp -d -t brbyte)
trap 'rm -rf -- "$tmp"' EXIT
for name in "$product" "$product.yaml" openapi.yaml; do
  fetch "$base/$name" "$tmp/$name" || die "não foi possível baixar $base/$name"
done
chmod +x "$tmp/$product"
# Moved only once every file arrived, so a failed download leaves the installed version as it was.
mkdir -p -- "$dir"
for name in "$product" "$product.yaml" openapi.yaml; do
  mv -f -- "$tmp/$name" "$dir/$name"
done

step "Conferindo o s2cmd"
installed=''
if command -v s2cmd >/dev/null 2>&1; then
  installed=$(s2cmd --document "$dir/$product.yaml" --version 2>/dev/null | head -n 1 || true)
fi
if [ -n "$installed" ] && at_least "$installed" 0.4.1; then
  printf 's2cmd %s já está instalado.\n' "$installed" >&2
else
  step "Instalando o s2cmd com o npm"
  if ! command -v npm >/dev/null 2>&1 || ! npm install -g --no-fund --no-audit --no-update-notifier --loglevel=error s2cmd@0.4; then
    warn "o npm não instalou o s2cmd. O $product funciona assim mesmo, baixando-o com npx a cada uso, o que leva alguns segundos. Para instalá-lo para todos os usuários: sudo npm install -g s2cmd@0.4"
  fi
fi

step "Criando o link $link"
mkdir -p -- "$bin"
if [ -e "$link" ] && [ ! -L "$link" ]; then
  die "$link já existe e não é um link: apague-o ou renomeie-o e rode este instalador de novo"
fi
ln -sf -- "$command" "$link"

path_note=''
case ":$PATH:" in
  *":$bin:"*) ;;
  *)
    case ${SHELL:-} in
      */zsh) rc=$HOME/.zshrc ;;
      */bash) rc=$HOME/.bashrc ;;
      *) rc=$HOME/.profile ;;
    esac
    line='export PATH="$HOME/.local/bin:$PATH"'
    if [ -f "$rc" ] && grep -qF "$line" "$rc"; then
      path_note="Abra um terminal novo para o PATH incluir $bin."
    elif ask "A pasta $bin não está no PATH. Adicioná-la em $rc? [S/n]" && case $answer in [nN]*) false ;; *) true ;; esac; then
      printf '\n# BrByte: comandos instalados em ~/.local/bin\n%s\n' "$line" >>"$rc"
      path_note="Abra um terminal novo para o PATH incluir $bin."
    else
      path_note="A pasta $bin não está no PATH: inclua-a, ou rode o comando como $link."
    fi
    ;;
esac

# The saved address, from the configuration as JSON: "api": "https://...".
saved=$("$command" config --json 2>/dev/null | sed -n 's/^ *"api": *"\(.*\)",\{0,1\}$/\1/p' | head -n 1 || true)
if [ -z "$api" ]; then
  if [ -n "$saved" ]; then hint="Enter mantém $saved"; else hint="como https://$product.seuprovedor.com.br:8443, ou Enter para depois"; fi
  if ask "Endereço do $label ($hint):"; then api=$answer; fi
fi
case $api in
  '') ;;
  http://* | https://*)
    if "$command" config set api "$api"; then saved=$api; else warn "o endereço não foi salvo. Para salvá-lo depois: $product config set api <endereço>"; fi
    ;;
  *) warn "o endereço precisa começar com http:// ou https://, e não foi salvo. Para salvá-lo depois: $product config set api https://$product.seuprovedor.com.br:8443" ;;
esac

add_mcp=''
if [ "$mcp" = no ]; then
  :
elif ! command -v claude >/dev/null 2>&1; then
  if [ "$mcp" = yes ]; then warn "o Claude Code não foi encontrado (o comando claude), e o servidor MCP não foi adicionado."; fi
elif [ "$mcp" = yes ]; then
  add_mcp=1
elif ask "Adicionar o $product ao Claude Code como servidor MCP? [S/n]"; then
  case $answer in [nN]*) ;; *) add_mcp=1 ;; esac
fi
if [ -n "$add_mcp" ]; then
  if [ -n "$(mcp_entry)" ]; then
    step "Substituindo o servidor MCP $product do Claude Code"
    claude mcp remove "$product" --scope user >/dev/null 2>&1 || true
  else
    step "Adicionando o $product ao Claude Code como servidor MCP"
  fi
  claude mcp add "$product" --scope user -- "$command" mcp serve >/dev/null || warn "o Claude Code não aceitou o servidor MCP. Veja como adicioná-lo à mão no guia."
fi

printf '\n%sPronto: o %s está instalado em %s.%s\n' "$green" "$product" "$dir" "$reset"
if [ -n "$path_note" ]; then printf '%s\n' "$path_note"; fi
if [ -z "$saved" ]; then printf 'Informe o endereço do %s:   %s config set api https://%s.seuprovedor.com.br:8443\n' "$label" "$product" "$product"; fi
printf 'Entre com seu usuário:          %s auth login\n' "$product"
printf 'Veja os comandos:               %s --help\n' "$product"
if [ -n "$add_mcp" ]; then printf 'No Claude Code, o servidor MCP aparece nas sessões novas; /mcp mostra o que foi carregado.\n'; fi
printf 'Guia: %s\n' "$guide"
