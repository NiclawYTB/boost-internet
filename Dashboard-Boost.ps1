#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
Import-Module (Join-Path $PSScriptRoot 'Dashboard-Tools.psm1') -Force

function Get-DefaultGateway {
  $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
    Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
    Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1
  if ($route) { return [string]$route.NextHop }
  return $null
}
function Get-NetworkSummary {
  $adapter = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.HardwareInterface } | Select-Object -First 1
  if (-not $adapter) { $adapter = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | Select-Object -First 1 }
  if (-not $adapter) { return [pscustomobject]@{Name='Aucune carte active';Link='—';IPv4='—';Dns='—'} }
  $ip = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex -ErrorAction SilentlyContinue
  $ipv4 = @($ip.IPv4Address | ForEach-Object { $_.IPAddress }) -join ', '
  $dns = @((Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses) -join ', '
  [pscustomobject]@{Name=[string]$adapter.Name;Link=[string]$adapter.LinkSpeed;IPv4=$(if($ipv4){$ipv4}else{'Non attribuée'});Dns=$(if($dns){$dns}else{'Non disponible'})}
}

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="Boost Internet" Height="860" Width="1240" MinHeight="720" MinWidth="920" WindowStartupLocation="CenterScreen" Background="#090F18" Foreground="#EAF1FA" FontFamily="Segoe UI" UseLayoutRounding="True" SnapsToDevicePixels="True">
 <Window.Resources>
  <SolidColorBrush x:Key="PanelBrush" Color="#121D2B"/>
  <SolidColorBrush x:Key="PanelAltBrush" Color="#0D1723"/>
  <SolidColorBrush x:Key="MutedBrush" Color="#8FA1B7"/>
  <SolidColorBrush x:Key="AccentBrush" Color="#65E0B0"/>
  <Style TargetType="{x:Type Button}">
   <Setter Property="Cursor" Value="Hand"/><Setter Property="FontSize" Value="12"/><Setter Property="Padding" Value="13,10"/>
   <Setter Property="BorderThickness" Value="1"/><Setter Property="BorderBrush" Value="#2B3B4E"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="{x:Type Button}">
    <Border x:Name="ButtonBorder" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8" Padding="{TemplateBinding Padding}">
     <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
    </Border>
    <ControlTemplate.Triggers>
     <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ButtonBorder" Property="BorderBrush" Value="#65E0B0"/><Setter TargetName="ButtonBorder" Property="Opacity" Value="0.92"/></Trigger>
     <Trigger Property="IsPressed" Value="True"><Setter TargetName="ButtonBorder" Property="Opacity" Value="0.78"/></Trigger>
     <Trigger Property="IsEnabled" Value="False"><Setter TargetName="ButtonBorder" Property="Opacity" Value="0.38"/></Trigger>
    </ControlTemplate.Triggers>
   </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="{x:Type TextBox}">
   <Setter Property="Background" Value="#0A1420"/><Setter Property="Foreground" Value="#EAF1FA"/><Setter Property="CaretBrush" Value="#65E0B0"/>
   <Setter Property="BorderBrush" Value="#304258"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="10,8"/><Setter Property="FontSize" Value="12"/>
  </Style>
 </Window.Resources>
 <Grid Margin="28">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <Grid Grid.Row="0" Margin="0,0,0,24">
   <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
   <StackPanel>
    <StackPanel Orientation="Horizontal"><Border Background="#173D36" CornerRadius="6" Padding="8,4"><TextBlock Text="BI" Foreground="#65E0B0" FontSize="12" FontWeight="Bold"/></Border><TextBlock Text="BOOST INTERNET" Foreground="#65E0B0" FontSize="11" FontWeight="Bold" VerticalAlignment="Center" Margin="10,0,0,0"/><TextBlock Text="NETWORK MONITOR" Foreground="#647991" FontSize="10" VerticalAlignment="Center" Margin="9,0,0,0"/></StackPanel>
    <TextBlock Text="Ton réseau, en temps réel." FontSize="29" FontWeight="SemiBold" Margin="0,9,0,0"/>
    <TextBlock Text="Surveille la latence, la stabilité et les performances de ta connexion." Foreground="#8FA1B7" FontSize="12" Margin="0,5,0,0"/>
   </StackPanel>
   <Border Grid.Column="1" Background="#142333" BorderBrush="#2A3B4E" BorderThickness="1" CornerRadius="10" Padding="15,11" VerticalAlignment="Center">
    <StackPanel Orientation="Horizontal"><Ellipse x:Name="StatusDot" Width="8" Height="8" Fill="#8291A5" Margin="0,0,9,0"/><StackPanel><TextBlock x:Name="StatusText" Text="Prêt à démarrer" Foreground="#D7E2EF" FontSize="12" FontWeight="SemiBold"/><TextBlock Text="SURVEILLANCE RÉSEAU" Foreground="#74879D" FontSize="9" Margin="0,3,0,0"/></StackPanel></StackPanel>
   </Border>
  </Grid>
  <Grid Grid.Row="1" Margin="0,0,0,18">
   <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
   <Border Grid.Column="0" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="0,0,9,0">
    <StackPanel><TextBlock Text="PING INTERNET" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="InternetPing" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="ms" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel><TextBlock x:Name="InternetSub" Text="Cible : 1.1.1.1" Foreground="#8194AA" FontSize="10" Margin="0,4,0,0"/></StackPanel>
   </Border>
   <Border Grid.Column="1" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="5,0">
    <StackPanel><TextBlock Text="PING PASSERELLE" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="GatewayPing" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="ms" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel><TextBlock x:Name="GatewaySub" Text="Ta box / ton routeur" Foreground="#8194AA" FontSize="10" Margin="0,4,0,0"/></StackPanel>
   </Border>
   <Border Grid.Column="2" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="9,0,0,0">
    <StackPanel><TextBlock Text="PERTES DE PAQUETS" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="LossValue" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="%" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel><TextBlock x:Name="LossSub" Text="Sur les tests Internet" Foreground="#8194AA" FontSize="10" Margin="0,4,0,0"/></StackPanel>
   </Border>
  </Grid>
  <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
   <Grid MinHeight="470">
    <Grid.ColumnDefinitions><ColumnDefinition Width="2.05*"/><ColumnDefinition Width="1*"/></Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="20" Margin="0,0,10,0">
     <Grid><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="260"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <Grid Grid.Row="0" Margin="0,0,0,15"><StackPanel><TextBlock Text="Stabilité de la connexion" FontSize="16" FontWeight="SemiBold"/><TextBlock Text="Évolution du ping · 60 dernières mesures" Foreground="#8FA1B7" FontSize="11" Margin="0,4,0,0"/></StackPanel><Border Background="#1B2C3D" CornerRadius="6" Padding="8,4" HorizontalAlignment="Right" VerticalAlignment="Center"><TextBlock x:Name="ChartScale" Text="En attente" Foreground="#A8B9CC" FontSize="10"/></Border></Grid>
      <Border Grid.Row="1" Background="#0A1420" BorderBrush="#203247" BorderThickness="1" CornerRadius="10" Padding="10"><Canvas x:Name="PingChart" ClipToBounds="True"/></Border>
      <Grid Grid.Row="2" Margin="0,17,0,0"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
       <StackPanel><TextBlock Text="MINIMUM" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/><TextBlock x:Name="MinPing" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,4,0,0"/></StackPanel>
       <StackPanel Grid.Column="1"><TextBlock Text="MOYENNE" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/><TextBlock x:Name="AvgPing" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,4,0,0"/></StackPanel>
       <StackPanel Grid.Column="2"><TextBlock Text="MAXIMUM" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/><TextBlock x:Name="MaxPing" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,4,0,0"/></StackPanel>
       <StackPanel Grid.Column="3"><TextBlock Text="JITTER" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/><TextBlock x:Name="JitterValue" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,4,0,0"/></StackPanel>
      </Grid>
      <Border Grid.Row="3" Background="#102A28" CornerRadius="8" Padding="11" Margin="0,17,0,0"><TextBlock Text="CONSEIL  ·  Compare le ping passerelle et le ping Internet pour repérer où la latence apparaît." Foreground="#9BD9C5" FontSize="10" TextWrapping="Wrap"/></Border>
     </Grid>
    </Border>
    <StackPanel Grid.Column="1">
     <Border Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="18" Margin="10,0,0,12">
      <StackPanel>
       <StackPanel Orientation="Horizontal"><TextBlock Text="Détails réseau" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="LOCAL" Foreground="#65E0B0" FontSize="9" FontWeight="Bold" VerticalAlignment="Center" Margin="9,2,0,0"/></StackPanel>
       <TextBlock Text="CARTE RÉSEAU" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,17,0,4"/><TextBlock x:Name="AdapterName" Text="Détection..." FontSize="12" TextWrapping="Wrap"/>
       <TextBlock Text="VITESSE DU LIEN" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,13,0,4"/><TextBlock x:Name="LinkSpeed" Text="—" FontSize="12"/>
       <TextBlock Text="ADRESSE IPv4" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,13,0,4"/><TextBlock x:Name="IpAddress" Text="—" FontSize="12" TextWrapping="Wrap"/>
       <TextBlock Text="SERVEURS DNS" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,13,0,4"/><TextBlock x:Name="DnsServers" Text="—" FontSize="12" TextWrapping="Wrap"/>
      </StackPanel>
     </Border>
     <Border Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="18" Margin="10,0,0,12">
      <StackPanel>
       <TextBlock Text="Outils de diagnostic" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,13"/>
       <TextBlock Text="CIBLE À TESTER" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,0,0,5"/>
       <TextBox x:Name="TargetHost" Text="1.1.1.1"/>
       <Button x:Name="StartButton" Content="▶  Démarrer la surveillance" Foreground="#07151A" Background="#65E0B0" BorderBrush="#65E0B0" Margin="0,11,0,0" FontWeight="Bold"/>
       <Button x:Name="StopButton" Content="Arrêter la surveillance" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0" IsEnabled="False"/>
       <Button x:Name="GamingButton" Content="Activer le mode Gaming" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
       <Separator Background="#2A3B4E" Margin="0,15,0,13"/>
       <TextBlock Text="TEST DE DÉBIT" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/>
       <Button x:Name="SpeedTestButton" Content="Mesurer le débit (7 Mo)" Foreground="#07151A" Background="#65E0B0" BorderBrush="#65E0B0" Margin="0,7,0,0" FontWeight="Bold"/>
       <TextBlock x:Name="SpeedResult" Text="Test non lancé" Foreground="#A8B9CC" FontSize="10" TextWrapping="Wrap" Margin="0,7,0,0"/>
       <Button x:Name="ExportButton" Content="Exporter l'historique CSV" Foreground="#DCE6F1" Background="#26384B" Margin="0,12,0,0"/>
       <TextBlock x:Name="LastUpdate" Text="Prêt · Démarre la surveillance pour collecter des mesures." Foreground="#8194AA" FontSize="10" TextWrapping="Wrap" Margin="0,12,0,0"/>
      </StackPanel>
     </Border>
     <Border Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="18" Margin="10,0,0,12">
      <StackPanel>
       <TextBlock Text="Optimisation" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,4"/>
       <TextBlock Text="Mesure avant/après, réglages sûrs, tout est annulable." Foreground="#8FA1B7" FontSize="10" TextWrapping="Wrap" Margin="0,0,0,11"/>
       <Button x:Name="BoostButton" Content="⚡  Booster ma connexion" Foreground="#07151A" Background="#65E0B0" BorderBrush="#65E0B0" FontWeight="Bold"/>
       <TextBlock Text="Administrateur · environ 2 min · rapport sur le Bureau" Foreground="#8194AA" FontSize="9" Margin="2,4,0,0"/>
       <Button x:Name="RevertButton" Content="Annuler les réglages" Foreground="#DCE6F1" Background="#26384B" Margin="0,10,0,0"/>
       <Separator Background="#2A3B4E" Margin="0,15,0,13"/>
       <TextBlock Text="RAPPORTS (LECTURE SEULE)" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/>
       <Button x:Name="DiagButton" Content="Diagnostic réseau" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
       <Button x:Name="FollowButton" Content="Suivi de stabilité (1 min)" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
       <Button x:Name="ReportButton" Content="Ouvrir le dernier rapport" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
      </StackPanel>
     </Border>
    </StackPanel>
   </Grid>
  </ScrollViewer>
  <Grid Grid.Row="3" Margin="0,17,0,0"><TextBlock Text="La surveillance est en lecture seule  ·  Seul « Booster » modifie des réglages (annulables)  ·  ICMP peut être filtré." Foreground="#687C92" FontSize="9" VerticalAlignment="Center"/><TextBlock Text="BOOST INTERNET  /  BETA" Foreground="#65E0B0" FontSize="9" FontWeight="Bold" HorizontalAlignment="Right" VerticalAlignment="Center"/></Grid>
 </Grid>
</Window>
'@
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)
$script:Controls = @{}
foreach ($name in @('StatusDot','StatusText','InternetPing','InternetSub','GatewayPing','GatewaySub','LossValue','LossSub','ChartScale','PingChart','MinPing','AvgPing','MaxPing','JitterValue','AdapterName','LinkSpeed','IpAddress','DnsServers','StartButton','StopButton','TargetHost','GamingButton','SpeedTestButton','SpeedResult','ExportButton','LastUpdate','BoostButton','RevertButton','DiagButton','FollowButton','ReportButton')) {
  $script:Controls[$name] = $window.FindName($name)
}
$c = $script:Controls
$gatewayAddress = Get-DefaultGateway
$network = Get-NetworkSummary
$c.AdapterName.Text = $network.Name
$c.LinkSpeed.Text = $network.Link
$c.IpAddress.Text = $network.IPv4
$c.DnsServers.Text = $network.Dns
$c.GatewaySub.Text = if ($gatewayAddress) { "Passerelle : $gatewayAddress" } else { 'Passerelle non détectée' }

$script:Samples = New-Object System.Collections.ArrayList
$script:Sent = 0
$script:Lost = 0
$script:GamingMode = $false
$script:PingTarget = '1.1.1.1'
$c.InternetSub.Text = 'Cible : ' + $script:PingTarget
$script:PingBusy = $false
$script:SpeedBusy = $false
$script:ModulePath = Join-Path $PSScriptRoot 'Dashboard-Tools.psm1'
$script:Jobs = New-Object System.Collections.ArrayList
# Un bloc de script ne peut pas s'executer sur un thread d'arriere-plan .NET (pas de runspace) :
# les mesures tournent dans un runspace PowerShell dedie, repris par un timer sur le thread de l'interface.
function Start-AsyncJob {
  param([string]$Script, [object[]]$Arguments, [scriptblock]$OnDone)
  $ps = [powershell]::Create()
  [void]$ps.AddScript($Script)
  foreach ($a in $Arguments) { [void]$ps.AddArgument($a) }
  $handle = $ps.BeginInvoke()
  [void]$script:Jobs.Add([pscustomobject]@{ PS = $ps; Handle = $handle; OnDone = $OnDone })
}
$script:PollTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:PollTimer.Interval = [TimeSpan]::FromMilliseconds(150)
$script:PollTimer.add_Tick({
  foreach ($job in @($script:Jobs)) {
    if (-not $job.Handle.IsCompleted) { continue }
    [void]$script:Jobs.Remove($job)
    $result = $null; $err = $null
    try { $result = $job.PS.EndInvoke($job.Handle) | Select-Object -Last 1 } catch { $err = $_.Exception.Message }
    if (-not $err -and $job.PS.Streams.Error.Count) { $err = $job.PS.Streams.Error[0].ToString() }
    $job.PS.Dispose()
    & $job.OnDone $result $err
  }
})
$script:PollTimer.Start()
$script:Timer = New-Object System.Windows.Threading.DispatcherTimer
$script:Timer.Interval = [TimeSpan]::FromSeconds(2)

function Draw-PingChart {
  $canvas = $script:Controls.PingChart
  $canvas.Children.Clear()
  $width = [Math]::Max(10,$canvas.ActualWidth)
  $height = [Math]::Max(10,$canvas.ActualHeight)
  if ($width -le 10 -or $height -le 10) { return }

  $left = 34; $right = 10; $top = 12; $bottom = 22
  $plotWidth = [Math]::Max(10,$width-$left-$right)
  $plotHeight = [Math]::Max(10,$height-$top-$bottom)
  $muted = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#60758D')
  $gridBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#203247')

  $values = @($script:Samples | Where-Object {$null -ne $_.InternetMs} | ForEach-Object {[double]$_.InternetMs})
  $maxValue = 20
  if ($values.Count -gt 0) { $maxValue = [Math]::Max(20,[Math]::Ceiling((($values | Measure-Object -Maximum).Maximum*1.2)/10)*10) }

  foreach ($fraction in @(0,0.25,0.5,0.75,1)) {
    $y = $top + ($plotHeight*$fraction)
    $line = New-Object System.Windows.Shapes.Line
    $line.X1=$left; $line.X2=($width-$right); $line.Y1=$y; $line.Y2=$y
    $line.Stroke=$gridBrush; $line.StrokeThickness=1
    [void]$canvas.Children.Add($line)
    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text=('{0:N0}' -f ($maxValue*(1-$fraction)))
    $label.Foreground=$muted; $label.FontSize=9
    [System.Windows.Controls.Canvas]::SetLeft($label,0)
    [System.Windows.Controls.Canvas]::SetTop($label,($y-7))
    [void]$canvas.Children.Add($label)
  }

  $startLabel = New-Object System.Windows.Controls.TextBlock
  $startLabel.Text='ANCIEN'; $startLabel.Foreground=$muted; $startLabel.FontSize=8
  [System.Windows.Controls.Canvas]::SetLeft($startLabel,$left)
  [System.Windows.Controls.Canvas]::SetTop($startLabel,($height-15))
  [void]$canvas.Children.Add($startLabel)
  $endLabel = New-Object System.Windows.Controls.TextBlock
  $endLabel.Text='MAINTENANT'; $endLabel.Foreground=$muted; $endLabel.FontSize=8
  [System.Windows.Controls.Canvas]::SetLeft($endLabel,($width-76))
  [System.Windows.Controls.Canvas]::SetTop($endLabel,($height-15))
  [void]$canvas.Children.Add($endLabel)

  $script:Controls.ChartScale.Text = if($values.Count){'ÉCHELLE 0–{0:N0} ms' -f $maxValue}else{'EN ATTENTE'}
  if ($values.Count -lt 2) { return }

  $points = New-Object System.Windows.Media.PointCollection
  for ($i=0;$i -lt $values.Count;$i++) {
    $x=$left+($plotWidth*$i/[Math]::Max(1,($values.Count-1)))
    $y=$top+$plotHeight-(($values[$i]/$maxValue)*$plotHeight)
    [void]$points.Add(([System.Windows.Point]::new($x,$y)))
  }
  $polyline=New-Object System.Windows.Shapes.Polyline
  $polyline.Points=$points
  $polyline.Stroke=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#65E0B0')
  $polyline.StrokeThickness=2.5
  $polyline.StrokeLineJoin='Round'
  [void]$canvas.Children.Add($polyline)

  $last = $points[$points.Count-1]
  $marker = New-Object System.Windows.Shapes.Ellipse
  $marker.Width=8; $marker.Height=8
  $marker.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#65E0B0')
  $marker.Stroke=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#D8FFF0')
  $marker.StrokeThickness=1
  [System.Windows.Controls.Canvas]::SetLeft($marker,($last.X-4))
  [System.Windows.Controls.Canvas]::SetTop($marker,($last.Y-4))
  [void]$canvas.Children.Add($marker)
}

$script:PingScript = {
  param($target,$gw,$gaming)
  $p=New-Object System.Net.NetworkInformation.Ping
  try {
    $im=$null; $is='Unavailable'
    try {$timeout=if($gaming){700}else{900};$r=$p.Send($target,$timeout);$is=[string]$r.Status;if($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success){$im=[double]$r.RoundtripTime}} catch {$is='Error'}
    $gm=$null; $gs='Unavailable'
    if($gw -and -not $gaming){try{$r=$p.Send($gw,900);$gs=[string]$r.Status;if($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success){$gm=[double]$r.RoundtripTime}}catch{$gs='Error'}}
    [pscustomobject]@{Time=Get-Date;Target=$target;GamingMode=[bool]$gaming;InternetMs=$im;InternetStatus=$is;GatewayMs=$gm;GatewayStatus=$gs}
  } finally {$p.Dispose()}
}
function Start-PingMeasure {
  if ($script:PingBusy) { return }
  $script:PingBusy = $true
  Start-AsyncJob -Script $script:PingScript.ToString() -Arguments @($script:PingTarget, $gatewayAddress, $script:GamingMode) -OnDone { param($r, $err) Complete-PingSample $r $err }
}
function Complete-PingSample {
  param($s, $err)
  $script:PingBusy = $false
  if($err -or -not $s){$script:Controls.LastUpdate.Text="Erreur de mesure : $err";return}  [void]$script:Samples.Add($s)
  while($script:Samples.Count -gt 60){$script:Samples.RemoveAt(0)}
  if($s.InternetStatus -eq 'Success'){
    $script:Sent++
    $script:Controls.InternetPing.Text=('{0:N0}' -f $s.InternetMs)
    $script:Controls.InternetPing.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#62D6A5')
  }else{
    $script:Sent++;$script:Lost++
    $script:Controls.InternetPing.Text='—'
    $script:Controls.InternetPing.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#FFB36B')
  }
  if($script:GamingMode){$script:Controls.GatewayPing.Text='Mode Gaming'}
  elseif($s.GatewayStatus -eq 'Success'){ 
    $script:Controls.GatewayPing.Text=('{0:N0}' -f $s.GatewayMs)
    $script:Controls.GatewayPing.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#62D6A5')
  }else{
    $script:Controls.GatewayPing.Text='—'
    $script:Controls.GatewayPing.Foreground=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#FFB36B')
  }
  $loss=if($script:Sent){[Math]::Round(($script:Lost/$script:Sent)*100,1)}else{0}
  $script:Controls.LossValue.Text=('{0:N1}' -f $loss)
  $script:Controls.LossSub.Text="$($script:Lost) échec(s) sur $($script:Sent) test(s)"
  $valid=@($script:Samples | Where-Object {$null -ne $_.InternetMs} | ForEach-Object {[double]$_.InternetMs})
  if($valid.Count){
    $script:Controls.MinPing.Text=('{0:N0} ms' -f (($valid|Measure-Object -Minimum).Minimum))
    $script:Controls.AvgPing.Text=('{0:N1} ms' -f (($valid|Measure-Object -Average).Average))
    $script:Controls.MaxPing.Text=('{0:N0} ms' -f (($valid|Measure-Object -Maximum).Maximum))
    $jitter=Get-BoostInternetJitter -Samples @($script:Samples)
    $script:Controls.JitterValue.Text=if($null -ne $jitter){('{0:N1} ms' -f $jitter)}else{'—'}
  }else{$script:Controls.MinPing.Text='N/D';$script:Controls.AvgPing.Text='N/D';$script:Controls.MaxPing.Text='N/D';$script:Controls.JitterValue.Text='N/D'}
  $script:Controls.LastUpdate.Text=('Dernière mesure : {0}' -f $s.Time.ToString('HH:mm:ss'))
  Draw-PingChart
}
$script:Timer.add_Tick({ Start-PingMeasure })
$c.StartButton.add_Click({
  if(-not $script:Timer.IsEnabled){
    $candidate=$c.TargetHost.Text.Trim()
    if([string]::IsNullOrWhiteSpace($candidate) -or $candidate -match '\s'){[System.Windows.MessageBox]::Show('Entre une adresse IP ou un nom de domaine valide.','Boost Internet') | Out-Null;return}
    $script:PingTarget=$candidate;$c.InternetSub.Text='Cible : '+$script:PingTarget
    $script:Samples.Clear();$script:Sent=0;$script:Lost=0
    $c.StatusText.Text='Surveillance active'
    $c.StatusDot.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#62D6A5')
    $c.StartButton.IsEnabled=$false;$c.StopButton.IsEnabled=$true
    $c.LastUpdate.Text='Collecte des premières mesures...'
    $script:Timer.Start()
    Start-PingMeasure
  }
})
$c.StopButton.add_Click({
  $script:Timer.Stop()
  $c.StatusText.Text='Prêt à démarrer'
  $c.StatusDot.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#8291A5')
  $c.StartButton.IsEnabled=$true;$c.StopButton.IsEnabled=$false
  $c.LastUpdate.Text='Surveillance en pause'
})
$c.GamingButton.add_Click({
  $script:GamingMode = -not $script:GamingMode
  if($script:GamingMode){
    $script:Timer.Interval=[TimeSpan]::FromSeconds(1)
    $c.GamingButton.Content='Désactiver le mode Gaming'
    $c.GatewayPing.Text='Mode Gaming'
    $c.StatusText.Text='Mode Gaming actif'
  }else{
    $script:Timer.Interval=[TimeSpan]::FromSeconds(2)
    $c.GamingButton.Content='Activer le mode Gaming'
    $c.StatusText.Text=if($script:Timer.IsEnabled){'Surveillance active'}else{'Prêt à démarrer'}
  }
})
function Complete-SpeedTest {
  param($r, $err)
  $script:SpeedBusy = $false
  $script:Controls.SpeedTestButton.IsEnabled=$true
  if($err -or -not $r){$script:Controls.SpeedResult.Text='Ã‰chec du test : '+$err;return}
  $script:Controls.SpeedResult.Text=("Down {0:N1} Mbps ({1:N2} MB/s)`nUp {2:N1} Mbps ({3:N2} MB/s)" -f $r.DownloadMbps,($r.DownloadMbps/8),$r.UploadMbps,($r.UploadMbps/8))
}
$c.SpeedTestButton.add_Click({
  if(-not $script:SpeedBusy){
    $script:SpeedBusy=$true
    $c.SpeedTestButton.IsEnabled=$false
    $c.SpeedResult.Text='Test en cours... environ 7 Mo de données seront transférés.'
    Start-AsyncJob -Script 'param($m) Import-Module $m -Force; Test-BoostInternetSpeed -DownloadMegabytes 5 -UploadMegabytes 2' -Arguments @($script:ModulePath) -OnDone { param($r, $err) Complete-SpeedTest $r $err }
  }
})
$c.ExportButton.add_Click({
  if($script:Samples.Count -eq 0){
    [System.Windows.MessageBox]::Show('Lance d''abord la surveillance pour collecter des mesures.','Boost Internet') | Out-Null
    return
  }
  $desktop=[Environment]::GetFolderPath('Desktop')
  $path=Join-Path $desktop ('BoostInternet-{0}.csv' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
  try{
    $file=Export-BoostInternetSamples -Samples @($script:Samples) -Path $path
    [System.Windows.MessageBox]::Show(('Historique exporté : '+$file.FullName),'Boost Internet') | Out-Null
  }catch{
    [System.Windows.MessageBox]::Show(('Impossible d''exporter : '+$_.Exception.Message),'Boost Internet') | Out-Null
  }
})

# --- Outils integres : les scripts sont dans le meme dossier que ce fichier ---
function Start-ToolWindow {
  param([string]$Script, [string]$Extra = '', [switch]$Admin)
  $path = Join-Path $PSScriptRoot $Script
  if (-not (Test-Path -LiteralPath $path)) { [System.Windows.MessageBox]::Show("Fichier introuvable : $Script",'Boost Internet') | Out-Null; return }
  $arg = '/c powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $path + '" ' + $Extra + ' & echo. & pause'
  try {
    if ($Admin) { Start-Process -FilePath 'cmd.exe' -ArgumentList $arg -WorkingDirectory $PSScriptRoot -Verb RunAs }
    else { Start-Process -FilePath 'cmd.exe' -ArgumentList $arg -WorkingDirectory $PSScriptRoot }
  } catch { <# demande administrateur refusee : rien a faire #> }
}
$c.BoostButton.add_Click({
  $msg = 'Le boost mesure ta connexion (environ 2 minutes), puis applique des réglages sûrs : DNS le plus rapide si le gain est net, économie d''énergie de la carte réseau coupée, partage P2P de Windows Update coupé.' + "`n`n" + 'Tout est annulable avec « Annuler les réglages ». Continuer ?'
  if ([System.Windows.MessageBox]::Show($msg,'Booster ma connexion','YesNo','Question') -eq 'Yes') { Start-ToolWindow -Script 'Boost-Connexion.ps1' -Admin }
})
$c.RevertButton.add_Click({ Start-ToolWindow -Script 'Boost-Connexion.ps1' -Extra '-Revert' -Admin })
$c.DiagButton.add_Click({ Start-ToolWindow -Script 'Diagnostic-Reseau.ps1' })
$c.FollowButton.add_Click({ Start-ToolWindow -Script 'Suivi-Connexion.ps1' })
$c.ReportButton.add_Click({
  $desktop = [Environment]::GetFolderPath('Desktop')
  $latest = @(Get-ChildItem -LiteralPath $desktop -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Rapport-Boost-Connexion-*.html' -or $_.Name -like 'Diagnostic-Reseau-*.txt' }) | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($latest) { Start-Process -FilePath $latest.FullName }
  else { [System.Windows.MessageBox]::Show('Aucun rapport trouvé sur le Bureau. Lance d''abord un boost ou un diagnostic.','Boost Internet') | Out-Null }
})

$c.PingChart.add_SizeChanged({Draw-PingChart})
$window.add_Closed({$script:Timer.Stop()})
[void]$window.ShowDialog()
