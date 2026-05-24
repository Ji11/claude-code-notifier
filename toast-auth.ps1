[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime] | Out-Null

$template = '<toast activationType="protocol" launch="claudecode:focus"><visual><binding template="ToastGeneric"><text>Claude Code 需要授权</text><text>点击切换到 Claude Code 窗口批准权限</text></binding></visual></toast>'

$x = New-Object Windows.Data.Xml.Dom.XmlDocument
$x.LoadXml($template)
$t = [Windows.UI.Notifications.ToastNotification]::new($x)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('ClaudeCode.Permission').Show($t)
