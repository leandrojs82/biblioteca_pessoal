$ErrorActionPreference = "Stop"

$base = $PSScriptRoot
$backup = Join-Path $base "backup-biblioteca.json"
$json = Join-Path $base "capas_metadados.json"
$manifesto = Join-Path $base "manifesto_capas.csv"

$livros = Get-Content -LiteralPath $backup -Raw -Encoding UTF8 | ConvertFrom-Json
$metadados = Get-Content -LiteralPath $json -Raw -Encoding UTF8 | ConvertFrom-Json

if (@($metadados).Count -ne 2) {
    throw "Esperados dois registros."
}

if (@($metadados.livro_id | Sort-Object -Unique).Count -ne 2) {
    throw "Identificadores duplicados."
}

Add-Type -AssemblyName System.Drawing

$resultados = foreach ($meta in $metadados) {

    $registros = @($livros | Where-Object {
        [string]$_.id -eq [string]$meta.id_legado
    })

    if ($registros.Count -ne 1) {
        throw "Registro ausente ou duplicado."
    }

    $livro = $registros[0]
    $id = [long]$meta.livro_id
    $usuario = ([guid]$meta.usuario_id).ToString()
    $caminho = "$usuario/$id.jpg"

    if ($id -le 0 -or $caminho -cne $meta.caminho_storage) {
        throw "Caminho Storage invalido."
    }

    if ($livro.title.Trim() -cne $meta.titulo.Trim()) {
        throw "Titulo divergente."
    }

    $capa = ([string]$livro.cover).Trim()
    $prefixo = "data:image/jpeg;base64,"

    if (-not $capa.StartsWith($prefixo)) {
        throw "Formato Base64 invalido."
    }

    if ($capa.Length -ne $meta.tamanho_base64) {
        throw "Tamanho Base64 divergente."
    }

    $bytes = [Convert]::FromBase64String(
        $capa.Substring($prefixo.Length)
    )

    if ($bytes.Length -ne $meta.tamanho_bytes) {
        throw "Tamanho binario divergente."
    }

    if ($bytes.Length -lt 4 -or $bytes.Length -gt 5000000) {
        throw "Tamanho de imagem invalido."
    }

    $sha = [System.Security.Cryptography.SHA256]::Create()

    try {
        $hash = [BitConverter]::ToString(
            $sha.ComputeHash($bytes)
        ).Replace("-", "").ToLowerInvariant()
    }
    finally {
        $sha.Dispose()
    }

    if ($hash -ne $meta.hash_sha256) {
        throw "Hash SHA-256 divergente."
    }

    $stream = [System.IO.MemoryStream]::new($bytes)
    $imagem = $null

    try {
        $imagem = [System.Drawing.Image]::FromStream(
            $stream, $false, $true
        )

        if ($imagem.RawFormat.Guid -ne [System.Drawing.Imaging.ImageFormat]::Jpeg.Guid) {
            throw "Formato JPEG invalido."
        }

        $largura = $imagem.Width
        $altura = $imagem.Height
    }
    finally {
        if ($null -ne $imagem) {
            $imagem.Dispose()
        }

        $stream.Dispose()
    }

    $pasta = Join-Path (Join-Path $base "capas") $usuario

    New-Item -ItemType Directory -Path $pasta -Force | Out-Null

    $destino = Join-Path $pasta "$id.jpg"

    if (Test-Path -LiteralPath $destino) {

        $hashExistente = (Get-FileHash -LiteralPath $destino -Algorithm SHA256).Hash

        if ($hashExistente -ne $hash) {
            throw "Arquivo existente com hash diferente."
        }

        $acao = "JA_EXISTENTE"
    }
    else {
        [System.IO.File]::WriteAllBytes($destino, $bytes)
        $acao = "CRIADO"
    }

    $hashFinal = (Get-FileHash -LiteralPath $destino -Algorithm SHA256).Hash

    if ($hashFinal -ne $meta.hash_sha256) {
        throw "Falha na integridade do arquivo."
    }

    [PSCustomObject]@{
        Livro          = $meta.titulo
        LivroId        = $id
        TamanhoBytes   = $bytes.Length
        Largura        = $largura
        Altura         = $altura
        SHA256         = $hash
        CaminhoStorage = $caminho
        Acao           = $acao
        Resultado      = "APROVADO"
    }
}

$resultados | Export-Csv -LiteralPath $manifesto -NoTypeInformation -Encoding UTF8

$resultados | Format-List

Write-Host "CONVERSAO CONCLUIDA"
Write-Host "Capas aprovadas: $(@($resultados).Count)"
