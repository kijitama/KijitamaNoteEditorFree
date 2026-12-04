function Initialize-EditorMenu($Window) {
    $menu = $Window.FindName('AppMenu')
    $definitions = Get-Content (Join-Path $appRoot 'Config/menu.json') -Raw | ConvertFrom-Json
    $gestures = @{}
    foreach ($group in $definitions.items) {
        $parent = [Windows.Controls.MenuItem]::new()
        $parent.Header = $group.label
        [void]$menu.Items.Add($parent)
        foreach ($definition in $group.children) {
            $item = [Windows.Controls.MenuItem]::new()
            $item.Header = $definition.label
            $item.Tag = $definition.command
            [void]$parent.Items.Add($item)
            if ($definition.command -in 'Settings','License') {
                $Window.RegisterName($definition.command,$item)
            } else {
                $item.Add_Click({
                    param($sender,$eventArgs)
                    switch ($sender.Tag) {
                        'OpenFile' { Invoke-EditorAction 'open' }
                        'Exit' { $script:window.Close() }
                        'About' { [void][Windows.MessageBox]::Show($script:window, "$($script:application.name)  $($script:application.version)", 'バージョン情報') }
                        default { $target = $script:window.FindName($sender.Tag); if ($target.IsEnabled) { $target.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent)) } }
                    }
                })
            }
            if ($definition.shortcut) {
                $gesture = [Windows.Input.KeyGestureConverter]::new().ConvertFromString($definition.shortcut)
                $gestures[$gesture] = $item
                $item.InputGestureText = $definition.shortcut
            }
        }
    }
    foreach ($binding in $definitions.buttonShortcuts) {
        $gesture = [Windows.Input.KeyGestureConverter]::new().ConvertFromString($binding.shortcut)
        $button = $Window.FindName($binding.command)
        $button.ToolTip = $binding.shortcut
        $gestures[$gesture] = $button
    }
    $Window.Add_PreviewKeyDown({
        param($sender,$eventArgs)
        foreach ($gesture in $gestures.Keys) {
            if ($gesture.Matches($sender,$eventArgs)) {
                $eventArgs.Handled = $true
                $target = $gestures[$gesture]
                if ($target.IsEnabled) {
                    $click = if ($target -is [Windows.Controls.Button]) { [Windows.Controls.Button]::ClickEvent } else { [Windows.Controls.MenuItem]::ClickEvent }
                    $target.RaiseEvent([Windows.RoutedEventArgs]::new($click))
                }
                break
            }
        }
    }.GetNewClosure())
}
