function Write-ArticleFile([string]$Path,[string]$Text) {
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try {[IO.File]::WriteAllText($temp,$Text,[Text.UTF8Encoding]::new($false));[IO.File]::Move($temp,$Path,$true)}
    finally {if(Test-Path -LiteralPath $temp){[IO.File]::Delete($temp)}}
}
function Get-ArticlePlainText($Node) {
    if($Node.type -eq 'text'){return [string]$Node.text}
    if($Node.type -eq 'hardBreak'){return "`n"}
    $parts=@(foreach($child in @($Node.content)){if($child){Get-ArticlePlainText $child}})
    $separator=if($Node.type -in @('doc','bulletList','orderedList','blockquote')){"`n`n"}else{''}
    return ($parts -join $separator)
}
function Read-ArticlePackage([string]$Path) {
    $value=Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable -Depth 100
    if($value.schema_version -notin @('kijitama-note-editor/1','kijitama-note-editor/2') -or $value.document.type -ne 'doc'){throw '対応する記事ファイルではありません。'}
    if($value.schema_version -eq 'kijitama-note-editor/2'){
        $base=[IO.Path]::GetFullPath((Split-Path $Path)).TrimEnd('\')+'\'
        $reference=$value.ai_request.reference_image
        if($reference -and $reference.path){
            if($reference.path -cnotmatch '^ai-reference/[a-f0-9]{64}\.(png|jpg|jpeg|webp)$'){throw 'AI参考画像の保存先が不正です。'}
            $reference.content_base64=[Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $base $reference.path)))
        }
        foreach($asset in @($value.assets)){
            if($asset.path -notmatch '^(images|attachments)/[a-f0-9]{64}\.[a-z0-9]{1,10}$'){throw '素材の保存先が不正です。'}
            $file=[IO.Path]::GetFullPath((Join-Path $base $asset.path))
            if(!$file.StartsWith($base,[StringComparison]::OrdinalIgnoreCase)){throw '素材が記事フォルダーの外にあります。'}
            if($asset.mime -notmatch '^(image/(png|jpeg|gif|webp|bmp)|application/octet-stream)$'){throw '素材形式が不正です。'}
            $asset.url='data:'+$asset.mime+';base64,'+[Convert]::ToBase64String([IO.File]::ReadAllBytes($file))
        }
    }
    foreach($asset in @($value.assets)){if($asset.url -notmatch '^data:(image/(png|jpeg|gif|webp|bmp)|application/octet-stream);base64,'){throw '素材形式が不正です。'}}
    return $value
}
function Save-ArticlePackage($Value,[string]$CurrentPath,[string]$DataRoot,[bool]$Copy=$false) {
    $saved=$Value|ConvertTo-Json -Depth 100|ConvertFrom-Json -AsHashtable -Depth 100
    $base=[IO.Path]::GetFullPath($DataRoot).TrimEnd('\')
    $reuse=$false
    if(!$Copy -and $saved.schema_version -eq 'kijitama-note-editor/2' -and $saved.article_id -match '^[a-f0-9]{32}$' -and $saved.first_saved_date -match '^\d{4}-\d{2}-\d{2}$'){
        $expected=Join-Path $base ($saved.first_saved_date+'/'+$saved.article_id+'/article.json')
        $reuse=$CurrentPath -and [IO.Path]::GetFullPath($CurrentPath).Equals([IO.Path]::GetFullPath($expected),[StringComparison]::OrdinalIgnoreCase)
    }
    if(!$reuse){
        if($saved.article_id){$saved.note_edit_url='';$saved.note_public_url=''}
        $saved.article_id=[guid]::NewGuid().ToString('N')
        $saved.first_saved_at=[datetimeoffset]::Now.ToString('o')
        $saved.first_saved_date=[datetime]::Now.ToString('yyyy-MM-dd')
    }
    $directory=Join-Path $base ($saved.first_saved_date+'/'+$saved.article_id)
    foreach($folder in @('','images','attachments')){$null=[IO.Directory]::CreateDirectory((Join-Path $directory $folder))}
    $saved.schema_version='kijitama-note-editor/2';$saved.updated_at=[datetimeoffset]::Now.ToString('o')
    $reference=$saved.ai_request.reference_image
    if($reference){
        $ext=[IO.Path]::GetExtension($reference.name).ToLowerInvariant()
        if($ext -notin '.png','.jpg','.jpeg','.webp'){throw 'AI参考画像の形式が不正です。'}
        if($reference.content_base64){
            $bytes=[Convert]::FromBase64String($reference.content_base64)
            $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
            $reference.path="ai-reference/$hash$ext"
            $null=[IO.Directory]::CreateDirectory((Join-Path $directory 'ai-reference'))
            [IO.File]::WriteAllBytes((Join-Path $directory $reference.path),$bytes)
            $reference.Remove('content_base64')
        }elseif($reference.path -cnotmatch '^ai-reference/[a-f0-9]{64}\.(png|jpg|jpeg|webp)$' -or !(Test-Path -LiteralPath (Join-Path $directory $reference.path) -PathType Leaf)){throw 'AI参考画像を保存できません。'}
    }
    foreach($asset in @($saved.assets)){
        if($asset.url -notmatch '^data:(image/(png|jpeg|gif|webp|bmp)|application/octet-stream);base64,(.*)$'){throw '素材形式が不正です。'}
        $encoded=$Matches[3];$mime=$Matches[1];$ext=if($Matches[2]){$Matches[2]}else{[IO.Path]::GetExtension($asset.name).TrimStart('.').ToLowerInvariant()}
        if($ext -notmatch '^[a-z0-9]{1,10}$'){$ext='bin'}
        $bytes=[Convert]::FromBase64String($encoded);$hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
        $kind=if($mime.StartsWith('image/')){'images'}else{'attachments'}
        $asset.path="$kind/$hash.$ext";$asset.mime=$mime
        $file=Join-Path $directory $asset.path
        if(!(Test-Path -LiteralPath $file)){[IO.File]::WriteAllBytes($file,$bytes)}
        $asset.Remove('url')
    }
    $path=Join-Path $directory 'article.json'
    Write-ArticleFile $path ($saved|ConvertTo-Json -Depth 100)
    # Plain text is a convenience export. The structured JSON remains authoritative.
    $warning=''
    try {Write-ArticleFile (Join-Path $directory 'article.txt') ($saved.title+"`n`n"+(Get-ArticlePlainText $saved.document))}
    catch {$warning='（本文テキストの書き出しに失敗しました。記事JSONは保存済みです）'}
    return @{path=$path;value=$saved;warning=$warning}
}


function Move-ArticleToTrash([string]$ArticlePath,[string]$DataRoot) {
    $base=[IO.Path]::GetFullPath($DataRoot).TrimEnd('\')
    $file=[IO.Path]::GetFullPath($ArticlePath)
    $relative=[IO.Path]::GetRelativePath($base,$file)
    if($relative -notmatch '^\d{4}-\d{2}-\d{2}\\[a-f0-9]{32}\\article\.json$'){throw '記事の保存先が不正です。'}
    if(!(Test-Path -LiteralPath $file -PathType Leaf)){throw '記事が見つかりません。'}
    $source=Split-Path $file
    $trash=Join-Path $base 'Trash'
    foreach($p in @($base,(Split-Path $source),$source,$trash)){
        if((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'リンクされたフォルダーは移動できません。'}
    }
    if(@(Get-ChildItem -LiteralPath $source -Recurse -Force -Attributes ReparsePoint).Count){throw '記事内にリンクが含まれるため移動できません。'}
    $destination=[IO.Path]::GetFullPath((Join-Path $trash ((Split-Path $source -Leaf)+'_'+[datetime]::Now.ToString('yyyyMMdd-HHmmss')+'_'+[guid]::NewGuid().ToString('N'))))
    if(!$source.StartsWith($base+'\',[StringComparison]::OrdinalIgnoreCase) -or !$destination.StartsWith($trash+'\',[StringComparison]::OrdinalIgnoreCase)){throw '移動先が不正です。'}
    $null=[IO.Directory]::CreateDirectory($trash)
    Move-Item -LiteralPath $source -Destination $destination -ErrorAction Stop
    return $destination
}

