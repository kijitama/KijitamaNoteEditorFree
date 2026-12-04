. (Join-Path $PSScriptRoot '../Config/LoadRuntime.ps1')
function Get-EditorSettingsPath { Join-Path $script:editorStorageRoot 'Data/Settings/settings.json' }
function Get-DefaultEditorSettings {
    return @{data_directory=(Join-Path $script:editorStorageRoot $script:editorRuntime.paths.articleData);autosave_enabled=$false;autosave_minutes=1}
}
function Read-EditorSettings {
    $path=Get-EditorSettingsPath
    if(Test-Path -LiteralPath $path){
        $stored=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json -AsHashtable
        if ($stored.Contains('data_directory') -and $null -eq $stored.data_directory) {
            $stored.data_directory=(Get-DefaultEditorSettings).data_directory
        }
        return Test-EditorSettings $stored
    }
    return Get-DefaultEditorSettings
}
function Test-EditorSettings($Value) {
    $path=([string]$Value.data_directory).Trim().Replace('¥','\')
    if(!$path -or ![IO.Path]::IsPathFullyQualified($path)){throw '保存先は C:\Data のような絶対パスで指定してください。'}
    $path=[IO.Path]::GetFullPath($path)
    if(Test-Path -LiteralPath $path -PathType Leaf){throw 'ファイルではなくフォルダーを指定してください。'}
    if($Value.autosave_enabled -isnot [bool] -or $Value.autosave_minutes -notin @(1,5)){throw '自動保存の設定が不正です。'}
    return @{data_directory=$path;autosave_enabled=$Value.autosave_enabled;autosave_minutes=[int]$Value.autosave_minutes}
}
function Get-ArticleDataRoot {
    if($script:editorSettings){return $script:editorSettings.data_directory}
    return (Join-Path $script:editorStorageRoot $script:editorRuntime.paths.articleData)
}
function Save-EditorSettings($Value) {
    $next=Test-EditorSettings $Value
    $path=Get-EditorSettingsPath
    $null=[IO.Directory]::CreateDirectory((Split-Path $path))
    $stored=$next.Clone()
    $defaultDirectory=(Get-DefaultEditorSettings).data_directory
    if ([IO.Path]::TrimEndingDirectorySeparator($next.data_directory) -eq [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($defaultDirectory))) {
        $stored.data_directory=$null
    }
    Write-ArticleFile $path ($stored|ConvertTo-Json)
    $script:editorSettings=$next
}
function Set-ActiveEditorSettings($Value) {
    $old=Get-ArticleDataRoot
    Save-EditorSettings $Value
    if($old -ne (Get-ArticleDataRoot) -and $script:articlePath){$script:dirty=$true}
    Update-AutoSaveTimer
    Refresh-ArticleList
}
function Invoke-ArticleAutoSave {
    if(!$script:editorSettings.autosave_enabled -or !$script:dirty -or !$script:ready -or $script:pending -or $script:settingsOpen){return}
    if($script:confirmingAction){return}
    Invoke-EditorAction 'autosave'
}
function Update-AutoSaveTimer {
    $script:autoSaveTimer.Stop()
    $script:autoSaveTimer.Interval=[TimeSpan]::FromMinutes($script:editorSettings.autosave_minutes)
    if($script:editorSettings.autosave_enabled){$script:autoSaveTimer.Start()}
}
function Initialize-EditorSettings {
    $script:editorSettings=Read-EditorSettings
    $script:settingsOpen=$false
    $script:autoSaveTimer=[Windows.Threading.DispatcherTimer]::new()
    $script:autoSaveTimer.Add_Tick({Invoke-ArticleAutoSave})
    Update-AutoSaveTimer
    $window.FindName('Settings').Add_Click({Invoke-EditorAction 'settings'})
}
function Show-EditorSettings {
    $script:settingsOpen=$true
    $dialog=[Windows.Markup.XamlReader]::Parse((Get-Content (Join-Path $appRoot 'Views/SettingsWindow.xaml') -Raw))
    Set-WindowAccent $dialog
    $dialog.Owner=$window
    Initialize-SettingsWindowSize $dialog
    $dialog.FindName('DataDirectory').Text=$editorSettings.data_directory
    $dialog.FindName('AutoSaveEnabled').IsChecked=$editorSettings.autosave_enabled
    $dialog.FindName('OneMinute').IsChecked=$editorSettings.autosave_minutes -eq 1
    $dialog.FindName('FiveMinutes').IsChecked=$editorSettings.autosave_minutes -eq 5
    $dialog.FindName('Intervals').IsEnabled=$editorSettings.autosave_enabled
    $dialog.FindName('AutoSaveEnabled').Add_Click({$dialog.FindName('Intervals').IsEnabled=[bool]$dialog.FindName('AutoSaveEnabled').IsChecked})
    $dialog.FindName('BrowseDirectory').Add_Click({
        Add-Type -AssemblyName System.Windows.Forms
        $picker=[Windows.Forms.FolderBrowserDialog]::new();$picker.Description='記事データ保存フォルダー';$picker.SelectedPath=$dialog.FindName('DataDirectory').Text
        try{if($picker.ShowDialog() -eq 'OK'){$dialog.FindName('DataDirectory').Text=$picker.SelectedPath}}finally{$picker.Dispose()}
    })
    $dialog.FindName('Cancel').Add_Click({$dialog.Close()})
    $dialog.FindName('Apply').Add_Click({
        try {
            Set-ActiveEditorSettings @{data_directory=$dialog.FindName('DataDirectory').Text;autosave_enabled=[bool]$dialog.FindName('AutoSaveEnabled').IsChecked;autosave_minutes=$(if($dialog.FindName('FiveMinutes').IsChecked){5}else{1})}
            Set-Status '設定を保存しました。既存の記事データは移動していません。'
            $dialog.Close()
        }catch{$dialog.FindName('SettingsError').Text=$_.Exception.Message}
    })
    try{$null=$dialog.ShowDialog()}finally{$script:settingsOpen=$false}
}


function Initialize-SettingsWindowSize($Dialog) {
    $sizePath=Join-Path $script:editorStorageRoot 'Data/Settings/settings-window-size.json'
    $area=[Windows.SystemParameters]::WorkArea
    $width=$Dialog.Width
    $height=$Dialog.Height
    try {
        if(Test-Path -LiteralPath $sizePath){
            $size=Get-Content -LiteralPath $sizePath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            if([double]::IsFinite([double]$size.width) -and [double]::IsFinite([double]$size.height) -and $size.width -gt 0 -and $size.height -gt 0){
                $width=[double]$size.width
                $height=[double]$size.height
            }
        }
    } catch { Write-Verbose $_.Exception.Message }
    $Dialog.Width=[Math]::Clamp($width,$Dialog.MinWidth,[Math]::Max($Dialog.MinWidth,$area.Width))
    $Dialog.Height=[Math]::Clamp($height,$Dialog.MinHeight,[Math]::Max($Dialog.MinHeight,$area.Height))
    $Dialog.Add_Closing({
        param($sender,$eventArgs)
        if($sender.Tag -eq 'ResetSize'){
            $path=Join-Path $script:editorStorageRoot 'Data/Settings/settings-window-size.json'
            if([IO.File]::Exists($path)){[IO.File]::Delete($path)}
            return
        }
        $bounds=$sender.RestoreBounds
        if(!$bounds.IsEmpty){
            try {
                Write-ArticleFile (Join-Path $script:editorStorageRoot 'Data/Settings/settings-window-size.json') (@{width=$bounds.Width;height=$bounds.Height}|ConvertTo-Json)
            } catch { Write-Verbose $_.Exception.Message }
        }
    })
}
