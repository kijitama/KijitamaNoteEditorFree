function Get-ArticleCoverThumbnail($Article,[string]$Directory) {
    if(!$Article.cover_asset_id){return $null}
    $asset=@($Article.assets|Where-Object id -eq $Article.cover_asset_id)|Select-Object -First 1
    if(!$asset -or $asset.path -notmatch '^images/[a-f0-9]{64}\.(png|jpeg|jpg|gif|webp|bmp)$'){return $null}
    try { return Read-EditorThumbnail (Join-Path $Directory $asset.path) 112 }
    catch { return $null }
}
function Read-EditorThumbnail([string]$Path,[int]$PixelWidth) {
    $stream=$null
    try {
        $stream=[IO.File]::OpenRead($path)
        $bitmap=[Windows.Media.Imaging.BitmapImage]::new()
        $bitmap.BeginInit()
        $bitmap.CacheOption=[Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bitmap.DecodePixelWidth=$PixelWidth
        $bitmap.StreamSource=$stream
        $bitmap.EndInit()
        $bitmap.Freeze()
        return $bitmap
    }
    finally {if($stream){$stream.Dispose()}}
}
function Get-ArticleListEntries([string]$DataRoot) {
    if(!(Test-Path -LiteralPath $DataRoot)){return}
    foreach($day in Get-ChildItem -LiteralPath $DataRoot -Directory){
        if($day.Name -notmatch '^\d{4}-\d{2}-\d{2}$'){continue}
        foreach($folder in Get-ChildItem -LiteralPath $day.FullName -Directory){
            $path=Join-Path $folder.FullName 'article.json'
            if(!(Test-Path -LiteralPath $path)){continue}
            try {
                $a=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json -AsHashtable -Depth 100
                if($a.schema_version -ne 'kijitama-note-editor/2' -or $a.document.type -ne 'doc'){continue}
                $date=[datetimeoffset]$a.first_saved_at
                [pscustomobject]@{Title=$(if([string]::IsNullOrWhiteSpace($a.title)){'無題の記事'}else{$a.title});Path=$path;Thumbnail=(Get-ArticleCoverThumbnail $a $folder.FullName);Date=$date;DateLabel=$date.LocalDateTime.ToString('yyyy/MM/dd HH:mm');Search=([string]$a.title+"`n"+(Get-ArticlePlainText $a.document))}
            } catch { $script:articleListErrors++ }
        }
    }
}
function Update-ArticleList {
    $query=$window.FindName('ArticleFilter').Text.Trim()
    $entries=$script:articleEntries
    $items=@($entries|Where-Object { !$query -or $_.Search.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0 }|Sort-Object Date,Path -Descending:$script:articleNewestFirst)
    $window.FindName('ArticleList').ItemsSource=$items
    $window.FindName('ArticleCount').Text=('{0}件（全{1}件）' -f $items.Count,$entries.Count)+$(if($script:articleListErrors){' · 読込不可 '+$script:articleListErrors+'件'}else{''})
    $window.FindName('ArticleEmpty').Visibility=if($items.Count){'Collapsed'}else{'Visible'}
    $window.FindName('ArticleEmpty').Text=if($query){'一致する記事はありません。'}else{'保存した記事がここに表示されます。'}
    $window.FindName('Newest').FontWeight=if($script:articleNewestFirst){'Bold'}else{'Normal'}
    $window.FindName('Oldest').FontWeight=if($script:articleNewestFirst){'Normal'}else{'Bold'}
}
function Refresh-ArticleList {
    $script:articleListErrors=0
    $script:articleEntries=@(Get-ArticleListEntries (Get-ArticleDataRoot))
    Update-ArticleList
}
function Set-LeftPanel([bool]$Show,[string]$View='') {
    if($View){$script:leftPanelView=$View}
    if(!$script:leftPanelView){$script:leftPanelView='list'}
    $window.FindName('ArticlePanel').Visibility=if($Show -and $script:leftPanelView -eq 'list'){'Visible'}else{'Collapsed'}
    $window.FindName('ArticleManagementPanel').Visibility=if($Show -and $script:leftPanelView -eq 'details'){'Visible'}else{'Collapsed'}
    $window.FindName('ArticleColumn').Width=[Windows.GridLength]::new($(if($Show){260}else{0}))
    $window.FindName('Open').Content=if($Show){'閉じる'}else{'開く'}
    if($Show){if($script:leftPanelView -eq 'list'){Refresh-ArticleList}else{Update-ArticleDetails}}
}
function Set-ArticleListPanel([bool]$Show) {Set-LeftPanel $Show 'list'}
function Initialize-ArticleList {
    $script:articleNewestFirst=$true;$script:articleEntries=@();$script:articleListErrors=0
    $window.FindName('Open').Add_Click({
        Set-LeftPanel ($window.FindName('ArticleColumn').Width.Value -eq 0)
    })
    $window.FindName('ShowArticleList').Add_Click({Set-ArticleListPanel $true})
    $window.FindName('ArticleFilter').Add_TextChanged({Update-ArticleList})
    $window.FindName('Newest').Add_Click({$script:articleNewestFirst=$true;Update-ArticleList})
    $window.FindName('Oldest').Add_Click({$script:articleNewestFirst=$false;Update-ArticleList})
    $window.FindName('RefreshArticles').Add_Click({Refresh-ArticleList})
    $window.FindName('ArticleList').Add_SelectionChanged({param($s,$e)
        if(!$s.SelectedItem -or !$script:ready -or $script:pending){return}
        $script:selectedArticlePath=$s.SelectedItem.Path
        Invoke-EditorAction 'openlisted'
        $s.SelectedIndex=-1
    })
}

function Initialize-ArticleDeleteMenu {
    $window.FindName('ArticleList').Add_PreviewMouseRightButtonDown({param($s,$e)
        $e.Handled=$true
        if(!$script:ready -or $script:pending){return}
        $container=[Windows.Controls.ItemsControl]::ContainerFromElement($s,$e.OriginalSource)
        if($container -isnot [Windows.Controls.ListBoxItem]){return}
        $menu=[Windows.Controls.ContextMenu]::new()
        $delete=[Windows.Controls.MenuItem]::new();$delete.Header='削除する';$delete.Tag=$container.DataContext
        $delete.Add_Click({param($sender,$args)
            if(!$script:ready -or $script:pending){return}
            $script:deleteArticleTarget=$sender.Tag
            Invoke-EditorAction 'deletearticle'
        })
        $null=$menu.Items.Add($delete);$menu.PlacementTarget=$container;$menu.IsOpen=$true
    })
}
function Confirm-DeleteArticle {
    $target=$script:deleteArticleTarget;$script:deleteArticleTarget=$null
    if(!$target){return}
    $current=$target.Path -eq $script:articlePath
    $message='「'+$target.Title+'」を削除しますか？'+[Environment]::NewLine+'記事と素材一式を設定した保存先のTrashフォルダーへ移動します。'
    if($current -and $script:dirty){$message+=[Environment]::NewLine+'編集中の変更も保存してから移動します。'}
    $script:confirmingAction=$true
    try{$answer=[Windows.MessageBox]::Show($window,$message,'記事の削除','YesNo','Question','No')}finally{$script:confirmingAction=$false}
    if($answer -ne 'Yes'){return}
    if($current -and $script:dirty){$null=Save-Article}
    $destination=Move-ArticleToTrash $target.Path (Get-ArticleDataRoot)
    if($current){$script:article=New-Article;$script:articlePath='';$script:dirty=$false;Show-Article}
    Refresh-ArticleList
    Set-Status ('ゴミ箱へ移動しました：'+$destination)
}
