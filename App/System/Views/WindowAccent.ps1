function Set-WindowAccent($Window) {
    $border = [Windows.Controls.Border]::new()
    $border.BorderThickness = [Windows.Thickness]::new(0, 4, 0, 0)
    $border.BorderBrush = '#A4E726'
    $content = $Window.Content
    $Window.Content = $null
    $border.Child = $content
    $Window.Content = $border
}
