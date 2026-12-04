function Update-ArticleDetails {
    if(!$window -or !$window.FindName('ArticleCreatedAt')){return}
    foreach($pair in @(@('ArticleCreatedAt','first_saved_at'),@('ArticleUpdatedAt','updated_at'))){
        $value='未保存'
        if($article[$pair[1]]){try{$value=([datetimeoffset]$article[$pair[1]]).LocalDateTime.ToString('yyyy-MM-dd HH:mm:ss')}catch{$value='確認できません'}}
        $window.FindName($pair[0]).Text=$value
    }
}
