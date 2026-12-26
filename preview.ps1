param([int]$Port = 4000)

# Loopback-only static preview using Windows PowerShell and built-in .NET.
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($PSScriptRoot) + [IO.Path]::DirectorySeparatorChar
$publicFolders = @('assets')
$publicFiles = @('index.html')
$mime = @{
    '.html' = 'text/html; charset=utf-8'; '.css' = 'text/css; charset=utf-8'
    '.js' = 'text/javascript; charset=utf-8'; '.svg' = 'image/svg+xml'
    '.jpeg' = 'image/jpeg'; '.jpg' = 'image/jpeg'; '.png' = 'image/png'
    '.gif' = 'image/gif'; '.webp' = 'image/webp'; '.ico' = 'image/x-icon'
    '.pdf' = 'application/pdf'; '.xml' = 'application/xml; charset=utf-8'
    '.woff' = 'font/woff'; '.woff2' = 'font/woff2'; '.mp4' = 'video/mp4'
}
$reload = @'
<script>
(() => {
  let version;
  setInterval(async () => {
    try {
      const response = await fetch('/__preview/version', {cache: 'no-store'});
      const next = await response.text();
      if (version !== undefined && version !== next) location.reload();
      version = next;
    } catch (_) {}
  }, 1500);
})();
</script>
'@
function Get-PreviewVersion {
    $files = @(foreach ($name in $publicFiles) {
        Get-Item -LiteralPath (Join-Path $root $name) -ErrorAction SilentlyContinue
    })
    foreach ($folder in $publicFolders) {
        $files += @(Get-ChildItem -LiteralPath (Join-Path $root $folder) -File -Recurse)
    }
    $signature = ($files | Sort-Object FullName | ForEach-Object {
        $_.FullName + ':' + $_.LastWriteTimeUtc.Ticks + ':' + $_.Length
    }) -join '|'
    $hash = [Security.Cryptography.SHA256]::Create()
    try { return [Convert]::ToBase64String($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($signature))) }
    finally { $hash.Dispose() }
}
$listener = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, $Port)
$listener.Start()
Write-Host "Local preview: http://127.0.0.1:$Port (Ctrl+C to stop)"
try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        try {
            $client.ReceiveTimeout = 2000
            $client.SendTimeout = 5000
            $stream = $client.GetStream()
            $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::ASCII, $false, 1024, $true)
            $request = $reader.ReadLine()
            if (-not $request) { continue }
            while ($reader.ReadLine()) {}
            $parts = $request.Split(' ')
            $method = $parts[0]
            $path = [Uri]::UnescapeDataString(($parts[1] -split '\?')[0])
            $status = '200 OK'
            $type = 'text/plain; charset=utf-8'
            $bytes = [byte[]]@()
            if ($method -notin @('GET', 'HEAD')) {
                $status = '405 Method Not Allowed'
            } elseif ($path -eq '/__preview/version') {
                $bytes = [Text.Encoding]::UTF8.GetBytes((Get-PreviewVersion))
            } else {
                $relative = $path.TrimStart('/').Replace('/', [IO.Path]::DirectorySeparatorChar)
                if (-not $relative) { $relative = 'index.html' }
                $full = [IO.Path]::GetFullPath((Join-Path $root $relative))
                $insideRoot = $full.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)
                $canonicalRelative = if ($insideRoot) { $full.Substring($root.Length) } else { '' }
                $first = ($canonicalRelative -split '[\\/]')[0]
                $allowed = $insideRoot -and
                    (($canonicalRelative -in $publicFiles) -or ($first -in $publicFolders))
                if ($allowed -and [IO.Directory]::Exists($full)) { $full = Join-Path $full 'index.html' }
                if (-not $allowed -or -not [IO.File]::Exists($full)) {
                    $status = '404 Not Found'
                    $bytes = [Text.Encoding]::UTF8.GetBytes('Page not found.')
                } else {
                $extension = [IO.Path]::GetExtension($full).ToLowerInvariant()
                $type = $mime[$extension]
                if (-not $type) { $type = 'application/octet-stream' }
                if ($extension -eq '.html') {
                    $html = [IO.File]::ReadAllText($full)
                    $bytes = [Text.Encoding]::UTF8.GetBytes($html.Replace('</body>', ($reload + '</body>')))
                } else { $bytes = [IO.File]::ReadAllBytes($full) }
                }
            }
            $header = "HTTP/1.1 $status`r`nContent-Type: $type`r`nContent-Length: $($bytes.Length)`r`nCache-Control: no-store`r`nConnection: close`r`n`r`n"
            $headerBytes = [Text.Encoding]::ASCII.GetBytes($header)
            $stream.Write($headerBytes, 0, $headerBytes.Length)
            if ($method -ne 'HEAD') { $stream.Write($bytes, 0, $bytes.Length) }
            $stream.Flush()
        } catch { Write-Verbose $_.Exception.Message }
        finally { $client.Close() }
    }
} finally { $listener.Stop() }
