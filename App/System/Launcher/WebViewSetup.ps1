function Test-EvergreenRuntime {
    $keyPath='SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
    foreach ($hive in 'CurrentUser','LocalMachine') {
        $base=[Microsoft.Win32.RegistryKey]::OpenBaseKey($hive,'Registry32')
        try {
            $key=$base.OpenSubKey($keyPath)
            if ($key) {
                try {
                    $version=$null
                    if ([version]::TryParse([string]$key.GetValue('pv'),[ref]$version) -and $version -gt [version]'0.0.0.0') { return $true }
                } finally { $key.Dispose() }
            }
        } finally { $base.Dispose() }
    }
    return $false
}

function Install-WebViewBindings($Archive,$Library,$Missing,$Hashes) {
    $zip=[IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        foreach ($relative in $Missing) {
            $destination=Join-Path $Library $relative
            $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
            $stage=$destination+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
            try {
                $matched=$false
                foreach ($entry in $zip.Entries) {
                    if ($entry.Name -ne [IO.Path]::GetFileName($relative)) { continue }
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$stage,$true)
                    if ((Get-FileHash -LiteralPath $stage).Hash -eq $Hashes[$relative]) {
                        [IO.File]::Move($stage,$destination,$true)
                        $matched=$true
                        break
                    }
                }
                if (!$matched) { throw "公式パッケージ内の部品を検証できませんでした ($relative)" }
            } finally { [IO.File]::Delete($stage) }
        }
    } finally { $zip.Dispose() }
}

function Initialize-WebViewDependencies {
    $settings=Get-Content (Join-Path $appRoot 'Config/webview2.json') -Raw | ConvertFrom-Json -AsHashtable
    $library=Join-Path $appRoot $script:editorRuntime.paths.webViewLibrary
    $arch=[Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString().ToLowerInvariant()
    $files=@('Microsoft.Web.WebView2.Core.dll','Microsoft.Web.WebView2.Wpf.dll',"runtimes/win-$arch/native/WebView2Loader.dll")
    $missing=@(foreach ($file in $files) {
        $path=Join-Path $library $file
        if (!$settings.sha256[$file]) { throw "対応するWebView2部品がありません ($file)" }
        if (!(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-FileHash -LiteralPath $path).Hash -ne $settings.sha256[$file]) { $file }
    })
    $needsRuntime=!(Test-EvergreenRuntime)
    if (!$missing.Count -and !$needsRuntime) { return $true }
    $items=@(if ($missing.Count) { 'アプリ用のWebView2部品（NuGet）' }; if ($needsRuntime) { 'Microsoft Edge WebView2 Runtime（インストールを含みます）' })
    $message="記事の編集に必要な次の部品をダウンロードしますか？"+[Environment]::NewLine+($items -join [Environment]::NewLine)
    if ([Windows.MessageBox]::Show($message,'初回起動の準備','YesNo','Question','No') -ne 'Yes') { return $false }
    $work=[IO.Directory]::CreateTempSubdirectory('Kijitama-WebView2-').FullName
    $archive=Join-Path $work 'webview2.nupkg'
    $setup=Join-Path $work 'MicrosoftEdgeWebview2Setup.exe'
    try {
        if ($missing.Count) {
            Invoke-WebRequest $settings.packageUrl -OutFile $archive -TimeoutSec $settings.downloadTimeoutSeconds
            Install-WebViewBindings $archive $library $missing $settings.sha256
        }
        if ($needsRuntime) {
            Invoke-WebRequest $settings.installerUrl -OutFile $setup -TimeoutSec $settings.downloadTimeoutSeconds
            $signature=Get-AuthenticodeSignature -LiteralPath $setup
            if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '(^|,\s*)O=Microsoft Corporation(,|$)') { throw 'Microsoftの署名を確認できませんでした。' }
            $process=Start-Process $setup -ArgumentList '/silent','/install' -WindowStyle Hidden -Wait -PassThru
            try {
                if ($process.ExitCode -ne 0 -or !(Test-EvergreenRuntime)) { throw "WebView2 Runtimeの導入を確認できませんでした ($($process.ExitCode))" }
            } finally { $process.Dispose() }
        }
        return $true
    } finally {
        [IO.File]::Delete($archive)
        [IO.File]::Delete($setup)
        [IO.Directory]::Delete($work)
    }
}
