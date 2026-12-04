function Show-EditorLicenses {
    $dialog=[Windows.Markup.XamlReader]::Parse((Get-Content (Join-Path $appRoot 'Views/LicenseWindow.xaml') -Raw))
    Set-WindowAccent $dialog
    $dialog.Owner=$window
    $list=$dialog.FindName('Documents')
    $list.ItemsSource=@(Get-Content (Join-Path $appRoot 'Config/licenses.json') -Raw | ConvertFrom-Json)
    $list.Add_SelectionChanged({
        $item=$list.SelectedItem
        if (!$item) { return }
        $dialog.FindName('Heading').Text=$item.title
        $dialog.FindName('Description').Text=$item.description
        $dialog.FindName('SourceUrl').Text=$item.source
        $body=$dialog.FindName('Original')
        $body.Visibility=if ($item.file) {'Visible'} else {'Collapsed'}
        if ($item.body) {
            $body.Visibility='Visible'
            $body.Text=$item.body -join [Environment]::NewLine
            $body.ScrollToHome()
        } elseif ($item.file) {
            try { $body.Text=[IO.File]::ReadAllText((Join-Path $appRoot $item.file)) }
            catch { $body.Text='ライセンス文書を読み込めませんでした。'+$item.file }
            $body.ScrollToHome()
        }
    })
    $list.SelectedIndex=0
    $null=$dialog.ShowDialog()
}
