# Instala o comando controllr, a linha de comando do Controllr, sem baixar o repositório inteiro.
#
#     irm https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.ps1 | iex
#
# irm só existe no PowerShell; no Prompt de Comando (cmd), a mesma linha vai dentro dele:
#
#     powershell -NoProfile -Command "irm https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.ps1 | iex"
#
# Com as respostas na linha de comando, para instalar ou atualizar sem perguntas:
#
#     & ([scriptblock]::Create((irm https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli/install.ps1))) -Api https://controllr.seuprovedor.com.br:8443 -Mcp
#
# Rodar de novo atualiza o comando e a especificação da API.
# -NoMcp não oferece o Claude Code, e -Uninstall remove o comando, a pasta do PATH e o servidor MCP.
# Os arquivos ficam em %LOCALAPPDATA%\BrByte\controllr, uma pasta que entra no PATH do usuário.
# As configurações que o comando salva ficam em %USERPROFILE%\.config\controllr e não são removidas.

param(
    [string]$Api = '',
    [switch]$Mcp,
    [switch]$NoMcp,
    [switch]$Uninstall
)

# A child scope: run through iex, this script shares the caller's session, whose settings must stay as they were.
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'

    $product = 'controllr'
    $label = 'Controllr'
    $base = 'https://raw.githubusercontent.com/BrByte/docs/main/controllr/cli'
    $guide = 'https://github.com/BrByte/docs/blob/main/controllr/docs/linha-de-comando.md'
    $dir = Join-Path $env:LOCALAPPDATA "BrByte\$product"
    $command = Join-Path $dir "$product.cmd"
    $document = Join-Path $dir "$product.yaml"
    $files = "$product.cmd", "$product.yaml", 'openapi.yaml'

    function Step([string]$text) { Write-Host "-> $text" -ForegroundColor Cyan }
    function Warn([string]$text) { Write-Host "Aviso: $text" -ForegroundColor Yellow }

    # Native commands answer through their exit code: under 'Stop', Windows PowerShell 5.1 turns their stderr into errors.
    function Native([scriptblock]$block) {
        $ErrorActionPreference = 'Continue'
        & $block
    }

    # The answer, or $null where no one can answer, such as a non-interactive session.
    function Ask([string]$question) {
        try { return ([string](Read-Host $question)).Trim() } catch { return $null }
    }

    function Same-Folder([string]$a, [string]$b) { return $a.Trim().TrimEnd('\') -ieq $b.TrimEnd('\') }

    # The user's PATH as stored, with %VARIABLES% unexpanded, so writing it back keeps them.
    function Get-UserPath {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment')
        try { return [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames') } finally { $key.Close() }
    }

    function Set-UserPath([string]$value) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
        try {
            # The kind it already has: a PATH stored as plain text stays plain text.
            $kind = 'ExpandString'
            if ($key.GetValueNames() -contains 'Path') { $kind = $key.GetValueKind('Path') }
            $key.SetValue('Path', $value, $kind)
        } finally { $key.Close() }
        # Setting a variable through .NET tells Windows the environment changed, so terminals opened from now on see the new PATH.
        [Environment]::SetEnvironmentVariable('BRBYTE_INSTALL', '1', 'User')
        # [NullString]: PowerShell would pass $null to .NET as an empty string, which leaves the variable behind.
        [Environment]::SetEnvironmentVariable('BRBYTE_INSTALL', [NullString]::Value, 'User')
    }

    # Whether this PowerShell was started only to run a command or a file, as from the Command Prompt, and ends with it:
    # the window it runs in belongs to another shell, whose PATH this script cannot change.
    # PowerShell takes any unambiguous start of a parameter name, so -c, -com and -Command are the same.
    function One-Shot {
        $names = @([Environment]::GetCommandLineArgs() | Select-Object -Skip 1 | ForEach-Object {
            if ($_ -match '^[-/]+([A-Za-z]+)$') { $Matches[1].ToLower() }
        })
        if ($names | Where-Object { $_.Length -ge 3 -and 'noexit'.StartsWith($_) }) { return $false }
        return [bool]($names | Where-Object {
            'command'.StartsWith($_) -or 'commandwithargs'.StartsWith($_) -or 'file'.StartsWith($_) -or
            'encodedcommand'.StartsWith($_) -or $_ -eq 'ec' -or $_ -eq 'cwa'
        })
    }

    function Has-Claude { return [bool](Get-Command claude -ErrorAction SilentlyContinue) }

    # Whether Claude Code has a server named after the product, and whether it runs this folder's command.
    function Mcp-Entry {
        if (-not (Has-Claude)) { return '' }
        $out = Native { claude mcp get $product 2>&1 | Out-String }
        if ($LASTEXITCODE -ne 0) { return '' }
        if ($out.IndexOf($dir, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return 'ours' }
        return 'other'
    }

    try {
        if ($Uninstall) {
            if ((Mcp-Entry) -eq 'ours') {
                Step "Removendo o servidor MCP $product do Claude Code"
                Native { claude mcp remove $product --scope user 2>&1 | Out-Null }
            }
            $entries = @((Get-UserPath) -split ';' | Where-Object { $_ })
            $kept = @($entries | Where-Object { -not (Same-Folder $_ $dir) })
            if ($kept.Count -ne $entries.Count) {
                Step 'Tirando a pasta do PATH'
                Set-UserPath ($kept -join ';')
            }
            if (Test-Path -LiteralPath $dir) {
                Step "Apagando $dir"
                Remove-Item -LiteralPath $dir -Recurse -Force
            }
            Write-Host ''
            $config = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME '.config' }
            Write-Host "O $product foi removido. As configurações salvas continuam em $(Join-Path $config $product)."
            return
        }

        Step 'Conferindo o Node.js'
        if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
            throw "o $product precisa do Node.js 22 ou mais recente. Instale-o de https://nodejs.org e rode este instalador de novo."
        }
        $nodeVersion = ([string](Native { node --version })).Trim()
        $major = 0
        if ($nodeVersion -match '^v(\d+)') { $major = [int]$Matches[1] }
        if ($major -lt 22) {
            throw "o $product precisa do Node.js 22 ou mais recente, e este computador tem o $nodeVersion. Atualize-o em https://nodejs.org e rode este instalador de novo."
        }

        Step "Baixando o $product para $dir"
        $temp = Join-Path ([IO.Path]::GetTempPath()) ("brbyte-$product-" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $temp | Out-Null
        try {
            # Windows PowerShell 5.1 may still offer only older TLS versions, which GitHub refuses.
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            foreach ($name in $files) {
                Invoke-WebRequest -UseBasicParsing -Uri "$base/$name" -OutFile (Join-Path $temp $name)
            }
            # Moved only once every file arrived, so a failed download leaves the installed version as it was.
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            foreach ($name in $files) {
                Move-Item -Force -LiteralPath (Join-Path $temp $name) -Destination (Join-Path $dir $name)
            }
        } finally {
            Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
        }

        Step 'Conferindo o s2cmd'
        $installed = $null
        if (Get-Command s2cmd -ErrorAction SilentlyContinue) {
            $installed = ([string](Native { s2cmd --document $document --version 2>$null } | Select-Object -First 1)).Trim() -as [version]
        }
        if ($installed -and $installed -ge [version]'0.4.1') {
            Write-Host "s2cmd $installed já está instalado."
        } else {
            Step 'Instalando o s2cmd com o npm'
            $global:LASTEXITCODE = 1
            if (Get-Command npm -ErrorAction SilentlyContinue) {
                Native { npm install -g --no-fund --no-audit --no-update-notifier --loglevel=error s2cmd@0.4 2>&1 | Out-Host }
            }
            if ($LASTEXITCODE -ne 0) {
                Warn "o npm não instalou o s2cmd. O $product funciona assim mesmo, baixando-o com npx a cada uso, o que leva alguns segundos."
            }
        }

        Step 'Colocando o comando no PATH'
        $pathChanged = $false
        $entries = @((Get-UserPath) -split ';' | Where-Object { $_ })
        if (-not ($entries | Where-Object { Same-Folder $_ $dir })) {
            Set-UserPath ((@($entries) + $dir) -join ';')
            $pathChanged = $true
        }
        if (-not (($env:Path -split ';') | Where-Object { $_ -and (Same-Folder $_ $dir) })) {
            $env:Path = "$env:Path;$dir"
        }

        $saved = ''
        try {
            $saved = [string](Native { & $command config --json 2>$null | Out-String } | ConvertFrom-Json).values.api
        } catch {
            $saved = ''
        }
        if (-not $Api) {
            if ($saved) { $hint = "Enter mantém $saved" } else { $hint = "como https://$product.seuprovedor.com.br:8443, ou Enter para depois" }
            $Api = Ask "Endereço do $label ($hint)"
        }
        if ($Api -and $Api -notmatch '^https?://') {
            Warn "o endereço precisa começar com http:// ou https://, e não foi salvo. Para salvá-lo depois: $product config set api https://$product.seuprovedor.com.br:8443"
        } elseif ($Api) {
            Native { & $command config set api $Api | Out-Host }
            if ($LASTEXITCODE -ne 0) { Warn "o endereço não foi salvo. Para salvá-lo depois: $product config set api <endereço>" }
            $saved = $Api
        }

        $addMcp = $false
        if ($NoMcp) {
            $addMcp = $false
        } elseif (-not (Has-Claude)) {
            if ($Mcp) { Warn 'o Claude Code não foi encontrado (o comando claude), e o servidor MCP não foi adicionado.' }
        } elseif ($Mcp) {
            $addMcp = $true
        } else {
            $answer = Ask "Adicionar o $product ao Claude Code como servidor MCP? [S/n]"
            $addMcp = ($null -ne $answer) -and ($answer -notmatch '^[nN]')
        }
        if ($addMcp) {
            if (Mcp-Entry) {
                Step "Substituindo o servidor MCP $product do Claude Code"
                Native { claude mcp remove $product --scope user 2>&1 | Out-Null }
            } else {
                Step "Adicionando o $product ao Claude Code como servidor MCP"
            }
            $arguments = @('mcp', 'add', $product, '--scope', 'user', '--', 'cmd', '/c', $command, 'mcp', 'serve')
            Native { & claude @arguments | Out-Null }
            if ($LASTEXITCODE -ne 0) { Warn 'o Claude Code não aceitou o servidor MCP. Veja como adicioná-lo à mão no guia.' }
        }

        Write-Host ''
        Write-Host "Pronto: o $product está instalado em $dir." -ForegroundColor Green
        if ($pathChanged -and (One-Shot)) {
            Write-Host "Abra um terminal novo para usar o ${product}: nos que já estavam abertos, como este, ele ainda não é encontrado."
        } elseif ($pathChanged) {
            Write-Host 'Nesta janela ele já funciona; nos terminais que já estavam abertos, só depois de abri-los de novo.'
        }
        if (-not $saved) { Write-Host "Informe o endereço do ${label}:   $product config set api https://$product.seuprovedor.com.br:8443" }
        Write-Host "Entre com seu usuário:          $product auth login"
        Write-Host "Veja os comandos:               $product --help"
        if ($addMcp) { Write-Host 'No Claude Code, o servidor MCP aparece nas sessões novas; /mcp mostra o que foi carregado.' }
        Write-Host "Guia: $guide"
    } catch {
        Write-Host ''
        Write-Host ("Erro: " + $_.Exception.Message) -ForegroundColor Red
    }
}
