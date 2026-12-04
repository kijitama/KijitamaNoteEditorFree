. (Join-Path $PSScriptRoot 'Menu.ps1')
. (Join-Path $PSScriptRoot 'Licenses.ps1')
. (Join-Path $PSScriptRoot '../Views/WindowAccent.ps1')
. (Join-Path $PSScriptRoot 'ArticleDetails.ps1')
. (Join-Path $PSScriptRoot 'LinkPreviews.ps1')
. (Join-Path $PSScriptRoot 'Settings.ps1')
function Test-EditorResourceUrl([uri]$Uri) {
    if($Uri.Scheme -ne 'https' -or $Uri.UserInfo -or !$Uri.IsDefaultPort){return $false}
    foreach($domain in @('kijitama-article.local','youtube.com','youtube-nocookie.com','ytimg.com','googlevideo.com','google.com','gstatic.com','googleapis.com','doubleclick.net')){
        if($Uri.Host -eq $domain -or ($domain -ne 'kijitama-article.local' -and $Uri.Host.EndsWith('.'+$domain,[StringComparison]::OrdinalIgnoreCase))){return $true}
    }
    return $false
}
. (Join-Path $PSScriptRoot 'ArticleList.ps1')
. (Join-Path $PSScriptRoot '../Models/ArticleStore.ps1')
function Send-Editor($Message) { $script:browser.CoreWebView2.PostWebMessageAsJson(($Message | ConvertTo-Json -Depth 100 -Compress)) }
function Set-Status([string]$Text) { $script:window.FindName('Status').Text=$Text }
function New-Article { return @{schema_version='kijitama-note-editor/1';title='';document=@{type='doc';content=@(@{type='paragraph'})};cover_asset_id='';assets=@()} }
function Show-Article {
    Update-ArticleDetails
    $script:ready=$false
    Send-Editor @{action='load';title=$script:article.title;document=$script:article.document;cover_asset_id=$script:article.cover_asset_id;assets=@($script:article.assets);readonly=$false}
}
function Save-Article([bool]$Choose=$false) {
    $value=$script:article.Clone()
    $result=Save-ArticlePackage $value $script:articlePath (Get-ArticleDataRoot) $Choose
    foreach($key in @('schema_version','article_id','first_saved_at','first_saved_date','updated_at','note_profile_id','note_edit_url','note_public_url')){$script:article[$key]=$result.value[$key]}
    $script:articlePath=$result.path;$script:dirty=$false
    Update-ArticleDetails
    if($window.FindName('ArticleList')){Refresh-ArticleList}
    Set-Status ('保存しました：'+$result.path+$result.warning)
    return $true
}
function Confirm-Leave {
    if(!$script:dirty){return $true}
    $script:confirmingAction=$true
    try{$choice=[Windows.MessageBox]::Show($window,'変更を保存しますか？','記事の保存','YesNoCancel','Question')}finally{$script:confirmingAction=$false}
    if($choice -eq 'Cancel'){return $false};if($choice -eq 'Yes'){return (Save-Article)};return $true
}
function Invoke-EditorAction([string]$Action) {
    if(!$script:ready -or $script:pending){return}
    $script:pending=$Action;Send-Editor @{action='snapshot'}
}
function Complete-EditorAction {
    $action=$script:pending;$script:pending=$null
    switch($action){
        settings {
            # Finish the WebView2 message callback before opening a modal dispatcher.
            $null=$window.Dispatcher.BeginInvoke([Action]{
                if ($window.IsVisible -and !$script:settingsOpen) { Show-EditorSettings }
            })
        }
        autosave {if($script:dirty){$null=Save-Article;Set-Status ('自動保存しました：'+[datetime]::Now.ToString('HH:mm:ss'))}}
        deletearticle {Confirm-DeleteArticle}
        save {$null=Save-Article}
        saveas {$null=Save-Article $true}
        new {if(Confirm-Leave){$script:article=New-Article;$script:articlePath='';$script:dirty=$false;Show-Article;Set-Status '新しい記事'}}
        openlisted {
            $target=$script:selectedArticlePath
            if($target -eq $script:articlePath){return}
            if(!(Confirm-Leave)){return}
            $candidate=Read-ArticlePackage $target
            $script:article=$candidate;$script:articlePath=$target;$script:dirty=$false
            Show-Article;Set-Status ('開きました：'+$target)
        }
        open {
            if(!(Confirm-Leave)){return}
            $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='記事JSON (article.json)|article.json|旧形式 (*.kjnote)|*.kjnote';$dialog.InitialDirectory=Get-ArticleDataRoot
            if($dialog.ShowDialog($window)){
                $candidate=Read-ArticlePackage $dialog.FileName
                $script:article=$candidate;$script:articlePath=$dialog.FileName;$script:dirty=$false;Show-Article;Set-Status ('開きました：'+$articlePath)
            }
        }
        close {if(Confirm-Leave){$script:allowClose=$true;$window.Close()}}
    }
}
function Initialize-ArticleManagementPanel {
    Update-ArticleDetails
    $window.FindName('ShowArticleDetails').Add_Click({Set-LeftPanel $true 'details'})
}

function Start-NoteEditor {
    $script:article=New-Article;$script:articlePath='';$script:dirty=$false;$script:pending=$null;$script:ready=$false;$script:allowClose=$false
    $script:window=[Windows.Markup.XamlReader]::Parse((Get-Content (Join-Path $appRoot 'Views/MainWindow.xaml') -Raw))
    Initialize-EditorMenu $window
    $window.Title=$script:application.name
    Set-WindowAccent $window
    $library=Join-Path $appRoot $script:editorRuntime.paths.webViewLibrary
    $arch=[Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture.ToString().ToLowerInvariant()
    $native=Join-Path $library "runtimes/win-$arch/native/WebView2Loader.dll"
    $null=[Runtime.InteropServices.NativeLibrary]::Load($native)
    Add-Type -Path (Join-Path $library 'Microsoft.Web.WebView2.Core.dll')
    Add-Type -Path (Join-Path $library 'Microsoft.Web.WebView2.Wpf.dll')
    $script:browser=[Microsoft.Web.WebView2.Wpf.WebView2]::new()
    $props=[Microsoft.Web.WebView2.Wpf.CoreWebView2CreationProperties]::new();$props.UserDataFolder=if($script:editorProfileDirectory){$script:editorProfileDirectory}else{Join-Path $script:editorStorageRoot $script:editorRuntime.paths.editorProfile};$browser.CreationProperties=$props
    $window.FindName('EditorHost').Children.Add($browser)|Out-Null
    $window.FindName('New').Add_Click({Invoke-EditorAction 'new'})
    Initialize-LinkPreviews
    Initialize-EditorSettings
    $window.FindName('License').Add_Click({Show-EditorLicenses})
    Initialize-ArticleList
    Initialize-ArticleManagementPanel
    Initialize-ArticleDeleteMenu
    $window.FindName('Save').Add_Click({Invoke-EditorAction 'save'})
    $window.FindName('SaveAs').Add_Click({Invoke-EditorAction 'saveas'})
    $window.Add_Closing({param($s,$e)
        if($script:allowClose){return}
        if($script:ready){$e.Cancel=$true;Invoke-EditorAction 'close'}
    })
    $window.Add_Closed({$script:timer.Stop();$script:autoSaveTimer.Stop();Stop-LinkPreviews;$browser.Dispose()})
    $script:init=$null
    $script:timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds($script:editorRuntime.pollMs.editor)
    $timer.Add_Tick({
        if(!$script:init.IsCompleted){return};$script:timer.Stop()
        try {
            $script:init.GetAwaiter().GetResult();$core=$browser.CoreWebView2
            $core.SetVirtualHostNameToFolderMapping('kijitama-article.local',(Join-Path $appRoot $script:editorRuntime.paths.editorAssets),[Microsoft.Web.WebView2.Core.CoreWebView2HostResourceAccessKind]::DenyCors)
            $core.Settings.IsStatusBarEnabled=$false
            $core.Add_NavigationStarting({param($s,$e) if($e.Uri -ne 'https://kijitama-article.local/index.html'){$e.Cancel=$true}})
            $core.Add_NewWindowRequested({param($s,$e) $e.Handled=$true})
            $core.Add_DownloadStarting({param($s,$e) $e.Cancel=$true})
            $core.Add_PermissionRequested({param($s,$e) $e.State=[Microsoft.Web.WebView2.Core.CoreWebView2PermissionState]::Deny})
            $core.AddWebResourceRequestedFilter('*',[Microsoft.Web.WebView2.Core.CoreWebView2WebResourceContext]::All)
            $core.Add_WebResourceRequested({param($s,$e) $uri=[uri]$e.Request.Uri;if($uri.Scheme -in @('http','https') -and !(Test-EditorResourceUrl $uri)){$e.Response=$s.Environment.CreateWebResourceResponse($null,403,'Offline','')}})
            $core.Add_WebMessageReceived({param($s,$e)
                if($e.Source -ne 'https://kijitama-article.local/index.html'){return}
                try {
                    $m=$e.WebMessageAsJson|ConvertFrom-Json -AsHashtable -Depth 100
                    switch($m.action){
                        editorStatus { Set-Status ([string]$m.message) }
                        openExternalLink {
                            $target=$null
                            if ([uri]::TryCreate([string]$m.url,[UriKind]::Absolute,[ref]$target) -and $target.Scheme -in 'http','https' -and $target.Host -and !$target.UserInfo) {
                                $start=[Diagnostics.ProcessStartInfo]::new($target.AbsoluteUri)
                                $start.UseShellExecute=$true
                                $process=[Diagnostics.Process]::Start($start)
                                if($process){$process.Dispose()}
                            }
                        }
                        requestLinkPreview {Request-LinkPreview $m.url}
                        ready {Show-Article}
                        initialized {$script:ready=$true;Set-Status 'オフライン編集 · 記事と素材は設定した保存フォルダーに保存します'}
                        state {$article.title=$m.title;$article.document=$m.document;$article.cover_asset_id=$m.cover_asset_id;$script:dirty=$true;Set-Status '未保存の変更があります'}
                        snapshot {
                            if($m.composing){$script:pending=$null;Set-Status '日本語入力を確定してから操作してください';return}
                            $article.title=$m.title;$article.document=$m.document;$article.cover_asset_id=$m.cover_asset_id;Complete-EditorAction
                        }
                        saveCoverCrop {
                            foreach($value in @($m.original,$m.cropped)){
                                if($value.Length -gt $script:editorRuntime.media.coverDataUrlChars -or $value -notmatch '^data:image/(png|jpeg|gif|webp|bmp);base64,'){throw 'アイキャッチの画像形式またはサイズが不正です。'}
                                $null=[Convert]::FromBase64String($value.Substring($value.IndexOf(',')+1))
                            }
                            $original=@($article.assets|Where-Object url -eq $m.original)|Select-Object -First 1
                            if(!$original){$original=@{id=[guid]::NewGuid().ToString('N');name=$m.name;url=$m.original};$article.assets+=$original}
                            $id=[guid]::NewGuid().ToString('N')
                            $article.assets+=@{id=$id;name='cover-cropped.png';url=$m.cropped;crop_source_id=$original.id}
                            $script:dirty=$true
                            Send-Editor @{action='coverCropSaved';assets=@($article.assets);selected=$id}
                        }
                        pick {
                            $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter=if($m.kind -eq 'image'){'画像|*.png;*.jpg;*.jpeg;*.gif;*.webp;*.bmp'}else{'すべてのファイル|*.*'}
                            if($dialog.ShowDialog($window)){
                                $bytes=[IO.File]::ReadAllBytes($dialog.FileName);if($bytes.Length -gt ($script:editorRuntime.media.imageMiB * 1MB)){throw ('画像は1枚{0}MB以内にしてください。' -f $script:editorRuntime.media.imageMiB)}
                                $ext=[IO.Path]::GetExtension($dialog.FileName).TrimStart('.').ToLowerInvariant();if($ext -eq 'jpg'){$ext='jpeg'}
                                $mime=if($ext -in @('png','jpeg','gif','webp','bmp')){'image/'+$ext}else{'application/octet-stream'};$id=[guid]::NewGuid().ToString('N');$article.assets+=@{id=$id;name=[IO.Path]::GetFileName($dialog.FileName);url=('data:'+$mime+';base64,'+[Convert]::ToBase64String($bytes))}
                                $script:dirty=$true;Send-Editor @{action='assets';assets=@($article.assets);selected=$id;request=$m.request}
                            }
                        }
                        removeAsset {$article.assets=@($article.assets|Where-Object id -ne $m.id);$script:dirty=$true;Send-Editor @{action='assets';assets=@($article.assets)}}
                        fatal {throw $m.message}
                    }
                } catch {$script:pending=$null;Set-Status ('処理できませんでした：'+$_.Exception.Message);Send-Editor @{action='error';message=$_.Exception.Message}}
            })
            $core.Navigate('https://kijitama-article.local/index.html')
        } catch {Set-Status ('起動できませんでした：'+$_.Exception.Message)}
    });$window.Add_ContentRendered({$script:init=$browser.EnsureCoreWebView2Async();$timer.Start()});$null=$window.ShowDialog()
}
