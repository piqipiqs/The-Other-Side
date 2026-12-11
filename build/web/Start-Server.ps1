$ErrorActionPreference = 'Stop'
$port = 8060
$root = $PSScriptRoot
if (-not $root) { $root = Split-Path -Parent $MyInvocation.MyCommand.Path }
$prefix = "http://localhost:$port/"

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)
try {
  $listener.Start()
} catch {
  Write-Host "Gagal menjalankan server di $prefix"
  Write-Host $_.Exception.Message
  Write-Host "Coba tutup aplikasi lain yang memakai port $port, lalu jalankan lagi."
  exit 1
}

Write-Host "THE OTHER SIDE - Web build"
Write-Host "Folder : $root"
Write-Host "URL    : $prefix"
Write-Host "Menutup jendela ini akan menghentikan server."
Start-Process $prefix

$mime = @{
  '.html' = 'text/html; charset=utf-8'
  '.js'    = 'text/javascript; charset=utf-8'
  '.mjs'   = 'text/javascript; charset=utf-8'
  '.wasm'  = 'application/wasm'
  '.pck'   = 'application/octet-stream'
  '.png'   = 'image/png'
  '.jpg'   = 'image/jpeg'
  '.jpeg'  = 'image/jpeg'
  '.ico'   = 'image/x-icon'
  '.css'   = 'text/css; charset=utf-8'
  '.json'  = 'application/json; charset=utf-8'
  '.svg'   = 'image/svg+xml'
  '.xml'   = 'application/xml'
  '.webmanifest' = 'application/manifest+json'
}

try {
  while ($listener.IsListening) {
    $context = $listener.GetContext()
    try {
      $localPath = $context.Request.Url.LocalPath
      $rel = [Uri]::UnescapeDataString($localPath).TrimStart('/')
      if ([string]::IsNullOrWhiteSpace($rel)) { $rel = 'index.html' }
      $full = [System.IO.Path]::GetFullPath((Join-Path $root $rel))
      $rootFull = [System.IO.Path]::GetFullPath($root)
      if (-not $full.StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) {
        $context.Response.StatusCode = 403
        $bytes = [System.Text.Encoding]::UTF8.GetBytes('Forbidden')
        $context.Response.ContentLength64 = $bytes.Length
        $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
      } elseif (Test-Path -LiteralPath $full -PathType Leaf) {
        $ext = [System.IO.Path]::GetExtension($full).ToLowerInvariant()
        $context.Response.ContentType = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { 'application/octet-stream' }
        $context.Response.AddHeader('Cache-Control', 'no-store')
        $length = (Get-Item -LiteralPath $full).Length
        $context.Response.ContentLength64 = $length
        if ($context.Request.HttpMethod -ne 'HEAD') {
          $stream = [System.IO.File]::OpenRead($full)
          try {
            $stream.CopyTo($context.Response.OutputStream)
          } finally {
            $stream.Dispose()
          }
        }
      } else {
        $context.Response.StatusCode = 404
        $bytes = [System.Text.Encoding]::UTF8.GetBytes('Not found')
        $context.Response.ContentLength64 = $bytes.Length
        $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
      }
    } catch {
      try {
        if ($context.Response.OutputStream.CanWrite) { $context.Response.StatusCode = 500 }
      } catch {}
    } finally {
      try { $context.Response.OutputStream.Close() } catch {}
    }
  }
} finally {
  try { $listener.Stop() } catch {}
  try { $listener.Close() } catch {}
}
