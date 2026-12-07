# Draws the full-screen sign. Started by hook.ps1; keep this file ASCII (PowerShell 5.1).
param(
    [ValidateSet('ask', 'done')][string]$Kind = 'ask',
    [string]$PayloadPath,          # JSON: title, detail, stateFile, id
    [string]$SnapshotPath          # render to a PNG instead of showing (for testing)
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing

Add-Type -Namespace AgentAlert -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
[DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int ht, uint flags);
'@

$config = @{ askSeconds = 0; doneSeconds = 15; sound = $true }
$configPath = Join-Path $PSScriptRoot 'config.json'
if (Test-Path -LiteralPath $configPath) {
    try {
        $c = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($k in @($config.Keys)) { if ($null -ne $c.$k) { $config[$k] = $c.$k } }
    } catch { }   # a broken config must not stop the alert
}

$payload = $null
if ($PayloadPath -and (Test-Path -LiteralPath $PayloadPath)) {
    $payload = Get-Content -LiteralPath $PayloadPath -Raw -Encoding UTF8 | ConvertFrom-Json
    Remove-Item -LiteralPath $PayloadPath -Force
}
$title = if ($payload.title) { $payload.title } elseif ($Kind -eq 'ask') { 'Your agent needs you' } else { 'Your agent is finished' }
$detail = [string]$payload.detail

$triangle = @'
<Canvas Width="400" Height="400">
  <Path Data="M200,82 L342,322 L58,322 Z" StrokeThickness="76" StrokeLineJoin="Round">
    <Path.Fill><LinearGradientBrush MappingMode="Absolute" StartPoint="165,130" EndPoint="265,303">
      <GradientStop Color="#F0283C" Offset="0"/><GradientStop Color="#F0283C" Offset="0.62"/>
      <GradientStop Color="#B80F22" Offset="0.62"/><GradientStop Color="#B80F22" Offset="1"/>
    </LinearGradientBrush></Path.Fill>
    <Path.Stroke><LinearGradientBrush MappingMode="Absolute" StartPoint="165,130" EndPoint="265,303">
      <GradientStop Color="#F0283C" Offset="0"/><GradientStop Color="#F0283C" Offset="0.62"/>
      <GradientStop Color="#B80F22" Offset="0.62"/><GradientStop Color="#B80F22" Offset="1"/>
    </LinearGradientBrush></Path.Stroke>
  </Path>
  <Path Fill="#FFF6EE" Data="M180,130 L220,130 L212,246 L188,246 Z"/>
  <Ellipse Fill="#FFF6EE" Canvas.Left="181" Canvas.Top="264" Width="38" Height="38"/>
</Canvas>
'@
$bellShape = 'M200,92 C132,92 108,146 108,202 C108,262 84,282 72,312 L328,312 C316,282 292,262 292,202 C292,146 268,92 200,92 Z M184,90 L184,62 Q184,52 194,52 L206,52 Q216,52 216,62 L216,90 M162,314 A38,38 0 0 0 238,314'
$bell = @"
<Canvas Width="400" Height="400">
  <Path Data="$bellShape" Stroke="#FF1F35" StrokeThickness="34" StrokeLineJoin="Round" Opacity="0.75">
    <Path.Effect><BlurEffect Radius="42"/></Path.Effect>
  </Path>
  <Path Data="$bellShape" Fill="#59E0142B" Stroke="#FF2A3F" StrokeThickness="18" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
  <Path Data="$bellShape" Stroke="#FFD9D6" StrokeThickness="5" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
</Canvas>
"@
$icon = if ($Kind -eq 'ask') { $triangle } else { $bell }

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Agent Alert" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize"
        WindowStartupLocation="Manual" Cursor="Hand">
  <Grid x:Name="Root" Background="#D9100A0C">
    <Grid.RowDefinitions>
      <RowDefinition Height="1*"/><RowDefinition Height="6*"/><RowDefinition Height="Auto"/><RowDefinition Height="1.2*"/>
    </Grid.RowDefinitions>
    <Viewbox Grid.Row="1" Stretch="Uniform">
      <Grid x:Name="Icon" RenderTransformOrigin="0.5,0.5">
        <Grid.CacheMode><BitmapCache RenderAtScale="2"/></Grid.CacheMode>
        $icon
      </Grid>
    </Viewbox>
    <StackPanel Grid.Row="2" Margin="48,12,48,0" HorizontalAlignment="Center">
      <TextBlock x:Name="TitleText" FontFamily="Segoe UI" FontWeight="SemiBold" FontSize="54" Foreground="#FFFFFF" TextAlignment="Center" TextWrapping="Wrap"/>
      <TextBlock x:Name="DetailText" FontFamily="Segoe UI" FontSize="24" Foreground="#F2D5D3" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="1000" MaxHeight="100" TextTrimming="CharacterEllipsis" Margin="0,10,0,0"/>
      <TextBlock Text="Click anywhere to close" FontFamily="Segoe UI" FontSize="18" Foreground="#C9AFAE" TextAlignment="Center" Margin="0,22,0,0"/>
    </StackPanel>
  </Grid>
</Window>
"@

function New-AlertWindow {
    $w = [Windows.Markup.XamlReader]::Parse($xaml)
    $w.FindName('TitleText').Text = $title
    $d = $w.FindName('DetailText')
    $d.Text = $detail
    if (-not $detail) { $d.Visibility = 'Collapsed' }
    $w
}

function Start-IconMotion($w) {
    if (-not [Windows.SystemParameters]::ClientAreaAnimation) { return }   # Windows "animation effects" off
    $icon = $w.FindName('Icon')
    $anim = New-Object Windows.Media.Animation.DoubleAnimation
    $anim.AutoReverse = $true
    $anim.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    $anim.EasingFunction = New-Object Windows.Media.Animation.SineEase -Property @{ EasingMode = 'EaseInOut' }
    if ($Kind -eq 'ask') {
        $t = New-Object Windows.Media.ScaleTransform
        $anim.From = 0.93; $anim.To = 1.0
        $anim.Duration = [Windows.Duration][TimeSpan]::FromMilliseconds(650)
        $icon.RenderTransform = $t
        $t.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, $anim)
        $t.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, $anim)
    } else {
        $icon.RenderTransformOrigin = '0.5,0.13'   # swing from the top of the bell
        $t = New-Object Windows.Media.RotateTransform
        $anim.From = -9; $anim.To = 9
        $anim.Duration = [Windows.Duration][TimeSpan]::FromMilliseconds(450)
        $icon.RenderTransform = $t
        $t.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $anim)
    }
}

if ($SnapshotPath) {
    $w = New-AlertWindow
    $root = $w.FindName('Root')
    $w.Content = $null
    $size = New-Object Windows.Size 1600, 900
    $root.Measure($size); $root.Arrange((New-Object Windows.Rect $size)); $root.UpdateLayout()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap 1600, 900, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($root)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create($SnapshotPath); $enc.Save($fs); $fs.Close()
    return
}

$script:windows = @()
$script:started = [DateTime]::UtcNow
$app = New-Object Windows.Application
$app.ShutdownMode = 'OnExplicitShutdown'

foreach ($screen in [Windows.Forms.Screen]::AllScreens) {
    $w = New-AlertWindow
    $b = $screen.Bounds
    $w.Left = $b.Left; $w.Top = $b.Top; $w.Width = 400; $w.Height = 300
    $w.Add_MouseDown({ $app.Shutdown() })
    $w.Show()
    $h = (New-Object Windows.Interop.WindowInteropHelper $w).Handle
    # NOACTIVATE + TOOLWINDOW: never take keyboard focus, stay out of Alt+Tab
    [void][AgentAlert.Native]::SetWindowLong($h, -20, ([AgentAlert.Native]::GetWindowLong($h, -20) -bor 0x08000080))
    [void][AgentAlert.Native]::SetWindowPos($h, [IntPtr](-1), $b.Left, $b.Top, $b.Width, $b.Height, 0x0010)
    Start-IconMotion $w
    $script:windows += $w
}

if ($config.sound) {
    if ($Kind -eq 'ask') { [Media.SystemSounds]::Exclamation.Play() } else { [Media.SystemSounds]::Asterisk.Play() }
}

# Close on timeout, or when the same session has moved on (its state file holds a newer id).
$limit = if ($Kind -eq 'ask') { [double]$config.askSeconds } else { [double]$config.doneSeconds }
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(300)
$timer.Add_Tick({
    if ($limit -gt 0 -and ([DateTime]::UtcNow - $script:started).TotalSeconds -ge $limit) { $app.Shutdown(); return }
    if ($payload.stateFile) {
        try { $now = [IO.File]::ReadAllText($payload.stateFile) } catch { return }
        if ($now -and -not $now.Contains($payload.id)) { $app.Shutdown() }
    }
})
$timer.Start()
[void]$app.Run()
