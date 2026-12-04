$script:editorStorageRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Kijitama/KijitamaNoteEditorFree'
$script:editorRuntime = Get-Content (Join-Path $PSScriptRoot 'runtime.json') -Raw | ConvertFrom-Json -AsHashtable
