param([string]$Url)
. (Join-Path $PSScriptRoot '../Config/LoadRuntime.ps1')
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Net.Http
function Assert-WebUrl([uri]$Uri){
 if($Uri.Scheme -notin @('http','https') -or $Uri.UserInfo -or !$Uri.IsDefaultPort -or $Uri.IsLoopback){throw 'Unsupported URL'}
 foreach($ip in [Net.Dns]::GetHostAddresses($Uri.DnsSafeHost)){
  $b=$ip.GetAddressBytes()
  if($ip.IsIPv4MappedToIPv6){$b=$ip.MapToIPv4().GetAddressBytes()}
  if([Net.IPAddress]::IsLoopback($ip) -or ($b.Length -eq 4 -and ($b[0] -in @(0,10,127,169) -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168))) -or ($b.Length -eq 16 -and ($ip.IsIPv6LinkLocal -or $ip.IsIPv6SiteLocal -or ($b[0] -band 254) -eq 252))){throw 'Private address'}
 }
}
function Fetch([uri]$Uri,[int]$Limit){
 for($i=0;$i -lt $script:editorRuntime.preview.maxRequests;$i++){
  Assert-WebUrl $Uri
  $response=$client.GetAsync($Uri,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
  try{
   if([int]$response.StatusCode -in @(301,302,303,307,308)){$Uri=[uri]::new($Uri,$response.Headers.Location);continue}
   $null=$response.EnsureSuccessStatusCode()
   if($response.Content.Headers.ContentLength -gt $Limit){throw 'Response too large'}
   $stream=$response.Content.ReadAsStreamAsync().GetAwaiter().GetResult();$memory=[IO.MemoryStream]::new()
   try{$buffer=[byte[]]::new(16384);while(($count=$stream.ReadAsync($buffer,0,$buffer.Length,$deadline.Token).GetAwaiter().GetResult()) -gt 0){if($memory.Length+$count -gt $Limit){throw 'Response too large'};$memory.Write($buffer,0,$count)};return @{bytes=$memory.ToArray();uri=$Uri;mime=[string]$response.Content.Headers.ContentType.MediaType;charset=[string]$response.Content.Headers.ContentType.CharSet}}finally{$stream.Dispose();$memory.Dispose()}
  }finally{$response.Dispose()}
 }
 throw 'Too many redirects'
}
$handler=[Net.Http.HttpClientHandler]::new();$handler.AllowAutoRedirect=$false;$handler.UseCookies=$false
$client=[Net.Http.HttpClient]::new($handler);$client.Timeout=[TimeSpan]::FromSeconds($script:editorRuntime.preview.requestSeconds);$client.DefaultRequestHeaders.UserAgent.ParseAdd('KijitamaNoteEditor/1.0 LinkPreview')
$deadline=[Threading.CancellationTokenSource]::new($script:editorRuntime.preview.totalMs)
try{
 $page=Fetch ([uri]$Url) $script:editorRuntime.preview.pageBytes
 $encoding=[Text.Encoding]::UTF8
 if($page.charset){try{$encoding=[Text.Encoding]::GetEncoding($page.charset.Trim('"'))}catch{}}
 $html=$encoding.GetString($page.bytes);$meta=@{}
 foreach($tag in [regex]::Matches($html,'(?is)<meta\b[^>]*>')){
  $attrs=@{}
  foreach($a in [regex]::Matches($tag.Value,'(?is)([\w:-]+)\s*=\s*(?:"([^"]*)"|''([^'']*)''|([^\s>]+))')){
   $attrs[$a.Groups[1].Value.ToLowerInvariant()]=[Net.WebUtility]::HtmlDecode(($a.Groups[2].Value+$a.Groups[3].Value+$a.Groups[4].Value))
  }
  $key=if($attrs.property){$attrs.property}else{$attrs.name};if($key -and $attrs.content){$meta[$key.ToLowerInvariant()]=$attrs.content}
 }
 $title=$meta['og:title'];if(!$title){$title=[Net.WebUtility]::HtmlDecode([regex]::Match($html,'(?is)<title[^>]*>(.*?)</title>').Groups[1].Value)}
 $description=$meta['og:description'];if(!$description){$description=$meta['description']}
 $title=([string]$title -replace '\s+',' ').Trim();$description=([string]$description -replace '\s+',' ').Trim()
 if($title.Length -gt $script:editorRuntime.preview.titleChars){$title=$title.Substring(0,$script:editorRuntime.preview.titleChars)};if($description.Length -gt $script:editorRuntime.preview.descriptionChars){$description=$description.Substring(0,$script:editorRuntime.preview.descriptionChars)}
 $image='';$imageUrl=$meta['og:image'];if(!$imageUrl){$imageUrl=$meta['twitter:image']}
 if($imageUrl){try{$picture=Fetch ([uri]::new($page.uri,$imageUrl)) $script:editorRuntime.preview.imageBytes;if($picture.mime -in @('image/png','image/jpeg','image/webp','image/gif')){$image='data:'+$picture.mime+';base64,'+[Convert]::ToBase64String($picture.bytes)}}catch{}}
 @{title=$title;description=$description;image=$image;host=([uri]$Url).DnsSafeHost}|ConvertTo-Json -Compress
}catch{@{title='';description='';image='';host='';failed=$true}|ConvertTo-Json -Compress}
finally{$deadline.Dispose();$client.Dispose()}
