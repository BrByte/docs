# Linha de comando do Controllr

`controllr` é a linha de comando do Controllr: cada operação da [API](../api/openapi.yaml) vira um comando, e uma parte delas é servida como ferramentas MCP para agentes de IA.
É o [s2cmd](https://softov.github.io/s2cmd/) lendo o arquivo `controllr.yaml` da pasta [`controllr/cli`](../cli/), que não guarda nenhuma credencial.

## Requisitos

- Node.js 22 ou mais recente; o s2cmd vem do npm e nada mais precisa ser instalado.
- Um operador do Controllr com permissão para o que os comandos vão fazer.

## Instalação

### Com o instalador

No Windows, no PowerShell:

```powershell
irm https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.ps1 | iex
```

`irm` só existe no PowerShell.
No Prompt de Comando (cmd), a mesma linha vai dentro dele, e o comando funciona nos terminais abertos depois:

```bat
powershell -NoProfile -Command "irm https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.ps1 | iex"
```

No Linux ou no macOS:

```sh
curl -fsSL https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.sh | sh
```

O instalador confere o Node.js, instala o s2cmd com o npm, baixa os arquivos da pasta [`controllr/cli`](../cli/) e coloca o comando `controllr` no `PATH`.
Depois ele pergunta o endereço do seu Controllr e se o `controllr` deve ser adicionado ao Claude Code como servidor MCP.

No Windows os arquivos ficam em `%LOCALAPPDATA%\BrByte\controllr`, pasta que entra no `PATH` do usuário: o comando funciona na janela do PowerShell que rodou o instalador e nos terminais abertos depois.
No Linux e no macOS eles ficam em `~/.local/share/brbyte/controllr`, com um link em `~/.local/bin`; se essa pasta não estiver no `PATH`, o instalador oferece incluí-la em `~/.zshrc`, `~/.bashrc` ou `~/.profile`, conforme o shell.
O instalador para sh não roda no Git Bash nem no Cygwin: no Windows, use o do PowerShell.

As respostas também podem ir na linha de comando, para instalar sem perguntas:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.ps1))) -Api https://controllr.seuprovedor.com.br:8443 -Mcp
```

```sh
curl -fsSL https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.sh | sh -s -- --api https://controllr.seuprovedor.com.br:8443 --mcp
```

| PowerShell | sh | O que faz |
|---|---|---|
| `-Api URL` | `--api URL` | Salva o endereço do Controllr. |
| `-Mcp` | `--mcp` | Adiciona o `controllr` ao Claude Code sem perguntar. |
| `-NoMcp` | `--no-mcp` | Não oferece o Claude Code. |
| `-Uninstall` | `--uninstall` | Remove o comando, a pasta do `PATH` e o servidor MCP; as configurações salvas ficam. |

Para atualizar o comando e a especificação da API, rode o instalador de novo: o endereço salvo e o login continuam valendo.

### Sem o instalador

Baixe este repositório, com Git ou pelo botão **Code > Download ZIP** do GitHub:

```sh
git clone https://github.com/BrByte/docs.git
```

A pasta `controllr/cli` tem tudo que o comando precisa: os scripts `controllr` (para sh) e `controllr.cmd` (para Windows), o `controllr.yaml` que eles leem e a especificação da API num arquivo só, `openapi.yaml`.
Coloque essa pasta no `PATH` uma vez e o comando `controllr` funciona em qualquer terminal e em qualquer pasta.

No Windows, no PowerShell, e depois abra um terminal novo:

```powershell
$dir = "C:\caminho\para\docs\controllr\cli"
[Environment]::SetEnvironmentVariable("Path", [Environment]::GetEnvironmentVariable("Path", "User") + ";$dir", "User")
```

No Linux ou no macOS, torne o script executável e crie um link para ele numa pasta do `PATH`; o script segue o link para achar o `controllr.yaml`:

```sh
chmod +x /caminho/para/docs/controllr/cli/controllr
ln -s /caminho/para/docs/controllr/cli/controllr ~/.local/bin/controllr
```

Sem um s2cmd instalado, os scripts o baixam com `npx` a cada comando, o que leva alguns segundos.
Para uma linha de comando mais rápida, instale-o uma vez:

```sh
npm install -g s2cmd@0.4
```

O mesmo comando atualiza um s2cmd já instalado; o `controllr` precisa da versão 0.4.1 ou mais recente.

Para atualizar a linha de comando e a documentação, rode `git pull` na pasta do repositório, ou baixe o ZIP de novo.

### Conferindo

```sh
controllr                                  # os comandos, agrupados por área
controllr controllrctl client list --help  # as opções de um comando
```

## Configuração

O instalador pergunta o endereço da área administrativa do seu Controllr.
Para informá-lo sem o instalador, ou mudá-lo depois, com o protocolo e a porta:

```sh
controllr config set api https://controllr.seuprovedor.com.br:8443
controllr config
```

A porta padrão é `8443` em HTTPS e `8080` em HTTP.
Enquanto o endereço não for informado, a ajuda e os comandos de configuração funcionam, e os comandos que chamam o servidor avisam que falta `{$config.api}`.

As configurações ficam em `~/.config/controllr/config.json` (`%USERPROFILE%\.config\controllr\config.json` no Windows) e valem onde quer que o `controllr` rode, inclusive quando um agente o inicia.
`controllr config` mostra cada valor e o arquivo de onde veio, e `controllr config keys` lista o que pode ser configurado.
A ajuda e os comandos de configuração nunca chamam o servidor.

## Login

Os comandos agem como o operador que entrou, inclusive as ferramentas de um agente.
Para um agente ou um script, crie um operador próprio, num grupo de permissões que libere só o que ele deve fazer.

### Cookie de sessão, o padrão

Entre uma vez; `auth login` pergunta o usuário e a senha, que não aparece enquanto é digitada:

```text
$ controllr auth login
username: operador
password:
authenticated: true
endpoint:      https://controllr.seuprovedor.com.br:8443
```

A senha é enviada uma vez e não é guardada.
Só o cookie da sessão é salvo, num arquivo que só o seu usuário lê, em `~/.local/state/s2cmd`, um por endereço.
Quando a sessão expira, os comandos avisam (`run auth login`) e basta entrar de novo.

```sh
controllr auth status
controllr controllrctl client list --limit 10 --json
controllr auth logout
```

`auth status` diz o modo e se ele tem o que precisa, sem mostrar a credencial.
`auth logout` apaga a sessão salva sem chamar o servidor.

### Basic, com a senha salva

No modo Basic o usuário e a senha vão em cada requisição, e nada expira:

```sh
controllr config set auth basic
controllr config set username operador
controllr config set password
```

`config set password` pergunta a senha sem mostrá-la, o que a mantém fora do histórico do terminal.
Ela fica salva em texto puro no arquivo de configurações acima, que `controllr config` mostra como `********`.
Com usuário e senha salvos, `auth login` também não pergunta nada.

### Pelo ambiente

`CONTROLLR_USERNAME` e `CONTROLLR_PASSWORD`, quando definidas, valem mais que as configurações salvas, para um script ou um uso pontual:

```sh
CONTROLLR_USERNAME=operador CONTROLLR_PASSWORD=... controllr controllrctl client total
```

`CONTROLLR_COOKIE`, quando definida, substitui a sessão salva por um cookie copiado do navegador; remova a variável para voltar à sessão salva.
`controllr config set auth none` não envia credencial nenhuma.

Uma requisição sem login válido recebe HTTP 401 com a mensagem `Server busy`.
O `controllr` mostra essa mensagem e diz o que fazer, como `run auth login` quando a sessão falta ou expirou.

## Comandos

O nome de um comando segue o caminho da API: `controllrctl client list` é `/controllrctl/client/list`, e `invoice-ctl invoice list` é `/invoice_ctl/invoice/list`.
A ajuda agrupa os comandos pelos títulos da documentação, como `Cliente` ou `Cobranças Observação`; o título não faz parte do comando.
Toda operação da especificação é um comando, inclusive as exclusões, que rodam sem pedir confirmação.

```sh
controllr controllrctl client list --where '[{"field":"client_complete_name","oper":10,"value":"silva"}]' --limit 20
controllr support-ctl ticket total-open --json
```

O filtro `--where` é uma lista JSON de condições, com o campo, o código da operação (`10` é "contém", sem diferenciar maiúsculas) e o valor; a tabela de códigos está no início da especificação.
No Windows PowerShell 5.1, escreva as aspas de dentro do JSON como `\"`, porque ele as remove ao chamar um programa; o PowerShell 7.3 ou mais recente as passa como estão.

As opções de cada comando são os campos da operação, com o mesmo nome, como `--client_pk`; `--help` as lista com a mesma descrição da documentação.
`--json` devolve a resposta do servidor em JSON, para um script.

Os envios de arquivo, como `controllrctl client import-csv` e `support-ctl annex upload`, recebem o arquivo em `--file CAMINHO`.
O arquivo é conferido antes de qualquer envio: precisa ser um arquivo comum de até 10 MB.

Não viram comandos as chamadas que outros sistemas fazem ao Controllr, como as notificações de pagamento dos bancos e as do WhatsApp, nem a conexão do chat e a página de impressão aberta pelo cliente.
`controllr sources --json` mostra os arquivos lidos, o número de operações e quantas são ferramentas MCP.

## Agentes de IA (MCP)

`controllr mcp serve` é um servidor MCP pela entrada e saída padrão, para um agente que o inicia como subprocesso.
As ferramentas são as operações de cadastro (clientes, contratos, estoque e equipe), cobrança, atendimento, AAA e fibra, sem as exclusões nem as listas de seleção da interface: 591 das 924 operações.
Todas as 924 continuam disponíveis como comandos.

```sh
controllr mcp tools   # as ferramentas que o agente recebe
```

As ferramentas incluem alterações e envios de arquivo: um agente pode enviar ao Controllr qualquer arquivo que o usuário que roda `mcp serve` consegue ler.
O servidor usa as mesmas configurações e a mesma sessão da linha de comando, então configure e entre antes, como acima.
`auth login` não é uma ferramenta: o agente não consegue entrar sozinho e, com sessão por cookie, avisa quando ela expirou.

### Claude Code

O instalador adiciona o `controllr` ao Claude Code quando você responde sim, ou com `-Mcp` (`--mcp` no sh).
À mão, com o caminho do script instalado, ou o da pasta `controllr/cli` de quem baixou o repositório:

```sh
claude mcp add controllr --scope user -- ~/.local/share/brbyte/controllr/controllr mcp serve
```

No Windows, um `.cmd` precisa de `cmd /c` na frente:

```powershell
claude mcp add controllr --scope user -- cmd /c $env:LOCALAPPDATA\BrByte\controllr\controllr.cmd mcp serve
```

`--scope user` oferece o servidor em todos os projetos.
Reinicie o Claude Code depois de adicionar, e use `/mcp` numa sessão para ver o que foi carregado.
Para remover: `claude mcp remove controllr --scope user`.

### Claude Desktop e outros clientes

O mesmo comando, na configuração `mcpServers` do cliente (`%APPDATA%\Claude\claude_desktop_config.json` no Claude Desktop para Windows):

```json
{
  "mcpServers": {
    "controllr": {
      "command": "cmd",
      "args": ["/c", "C:\\Users\\SEU_USUARIO\\AppData\\Local\\BrByte\\controllr\\controllr.cmd", "mcp", "serve"]
    }
  }
}
```

No Linux ou no macOS, `"command"` é o caminho do script `controllr`, como `/home/SEU_USUARIO/.local/share/brbyte/controllr/controllr`, e `"args"` é `["mcp", "serve"]`.
Um cliente que carrega a definição de todas as ferramentas de uma vez gasta boa parte do contexto com 591 ferramentas; para ele, prefira o Claude Code, que as carrega conforme a necessidade.

## Veja também

- [Visualizador da API](https://brbyte.github.io/docs/)
- [Documentação do s2cmd](https://softov.github.io/s2cmd/)
