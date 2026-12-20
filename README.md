# Documentação BrByte

Documentação pública dos produtos BrByte para quem integra sistemas com eles: as APIs, a linha de comando e, aos poucos, guias e regras de uso.

**Visualizador da API: [brbyte.github.io/docs](https://brbyte.github.io/docs/)**

## Produtos

| Produto | API | Linha de comando | Guias |
| --- | --- | --- | --- |
| Controllr, gestão para provedores de internet | [controllr/api](controllr/api/openapi.yaml) | [controllr/cli](controllr/cli/) | [controllr/docs](controllr/docs/) |
| BrbOS, o sistema base dos servidores BrByte; por enquanto, o DNS | [brbos/api](brbos/api/openapi.yaml) | [brbos/cli](brbos/cli/) | [brbos/docs](brbos/docs/) |

## Estrutura

Cada produto tem uma pasta com:

- `api/`: a especificação OpenAPI, com `openapi.yaml` como ponto de entrada e um arquivo por operação em `paths/`;
- `cli/`: o comando de linha de comando do produto, que também serve as operações como ferramentas MCP para agentes de IA, com os instaladores e a especificação num arquivo só, `openapi.yaml`;
- `docs/`: guias de uso, como o da linha de comando;
- `rules/`: regras de uso da API.

Na raiz ficam o visualizador (`index.html` e `assets/`), que o GitHub Pages publica no endereço acima.

## Usar a especificação

A especificação está dividida em vários arquivos ligados por `$ref`.
Para importá-la numa ferramenta (Postman, Insomnia, um gerador de cliente), use o arquivo `api/openapi.yaml` de uma cópia deste repositório, para que os caminhos relativos sejam encontrados, ou o endereço publicado, como `https://brbyte.github.io/docs/controllr/api/openapi.yaml`, numa ferramenta que siga referências remotas.
Para uma ferramenta que não siga referências, `cli/openapi.yaml` tem a mesma especificação num arquivo só.

Cada operação diz em que área do sistema funciona e qual permissão o operador precisa ter.
O login e as duas formas de autenticação, cookie de sessão e Basic, estão descritos na operação `/login` e na seção de autenticação de cada especificação.

## Linha de comando

`controllr` e `brbos` transformam cada operação da API num comando e servem uma parte delas como ferramentas MCP para agentes de IA.
Precisam do Node.js 22 ou mais recente, e o instalador cuida do resto, sem baixar o repositório.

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

Para o BrbOS, troque `controllr` por `brbos` no endereço.
Os guias explicam o que o instalador faz, como instalar sem ele, configurar e entrar:

- [Linha de comando do Controllr](controllr/docs/linha-de-comando.md)
- [Linha de comando do BrbOS](brbos/docs/linha-de-comando.md)
