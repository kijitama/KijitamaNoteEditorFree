$ErrorActionPreference='Stop'
if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'PowerShell 7で起動してください。' }
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    Start-Process (Get-Command pwsh).Source -ArgumentList @('-NoProfile','-STA','-WindowStyle','Hidden','-File',('"'+$PSCommandPath+'"')) -WindowStyle Hidden
    return
}
$script:appRoot=$PSScriptRoot
$script:root=Split-Path $appRoot
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
try {
    . (Join-Path $appRoot 'Controllers/Main.ps1')
    . (Join-Path $appRoot 'Launcher/WebViewSetup.ps1')
    if (!(Initialize-WebViewDependencies)) { return }
    $script:application=Get-Content (Join-Path $appRoot 'Config/application.json') -Raw | ConvertFrom-Json
    Start-NoteEditor
} catch {
    [Windows.MessageBox]::Show($_.Exception.Message,'起動できませんでした') | Out-Null
}
