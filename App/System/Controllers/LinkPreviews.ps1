. (Join-Path $PSScriptRoot '../Config/LoadRuntime.ps1')
function Initialize-LinkPreviews {
 $script:previewJobs=[Collections.Generic.List[object]]::new()
 $script:previewTimer=[Windows.Threading.DispatcherTimer]::new();$previewTimer.Interval=[TimeSpan]::FromMilliseconds($script:editorRuntime.pollMs.linkPreview)
 $previewTimer.Add_Tick({
  foreach($job in @($script:previewJobs.ToArray())){
   if(!$job.handle.IsCompleted){continue}
   try{
    $result=($job.worker.EndInvoke($job.handle)|Select-Object -Last 1)|ConvertFrom-Json -AsHashtable
    if(!$result){$result=@{failed=$true}}
    Send-Editor @{action='linkPreview';url=$job.url;preview=$result}
   }catch{Send-Editor @{action='linkPreview';url=$job.url;preview=@{failed=$true}}}
   finally{$job.worker.Dispose();$script:previewJobs.Remove($job)|Out-Null}
  }
 });$previewTimer.Start()
}
function Request-LinkPreview([string]$Url){
 if($Url.Length -gt $script:editorRuntime.preview.urlChars -or $Url -notmatch '^https?://'){return}
 if($script:previewJobs.Count -ge $script:editorRuntime.preview.concurrentJobs){Send-Editor @{action='linkPreview';url=$Url;preview=@{retry=$true}};return}
 $worker=[PowerShell]::Create();$null=$worker.AddCommand((Join-Path $appRoot 'Services/LinkPreviewWorker.ps1')).AddParameter('Url',$Url)
 $handle=$worker.BeginInvoke();$script:previewJobs.Add(@{worker=$worker;handle=$handle;url=$Url})
}
function Stop-LinkPreviews {
 if($script:previewTimer){$script:previewTimer.Stop()}
 foreach($job in @($script:previewJobs.ToArray())){$job.worker.Stop();$job.worker.Dispose()}
 $script:previewJobs.Clear()
}
