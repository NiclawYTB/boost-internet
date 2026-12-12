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
 Title="Boost Internet" Height="820" Width="1080" MinHeight="740" MinWidth="880" WindowStartupLocation="CenterScreen" Background="#0B1018" Foreground="#E8EEF7" FontFamily="Segoe UI">
 <Grid Margin="26">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <Grid Grid.Row="0" Margin="0,0,0,22">
   <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
   <StackPanel><TextBlock Text="BOOST INTERNET" FontSize="12" FontWeight="Bold" Foreground="#62D6A5"/><TextBlock Text="Tableau de bord" FontSize="30" FontWeight="SemiBold" Margin="0,5,0,0"/><TextBlock Text="Surveille ta connexion en direct, sans modifier tes réglages." Foreground="#91A0B4" FontSize="13" Margin="0,4,0,0"/></StackPanel>
   <Border Grid.Column="1" Background="#172331" CornerRadius="10" Padding="14,9" VerticalAlignment="Center"><StackPanel Orientation="Horizontal"><Ellipse x:Name="StatusDot" Width="8" Height="8" Fill="#8291A5" Margin="0,0,9,0"/><TextBlock x:Name="StatusText" Text="Surveillance arrêtée" Foreground="#B8C5D6" FontSize="12" VerticalAlignment="Center"/></StackPanel></Border>
  </Grid>
  <Grid Grid.Row="1" Margin="0,0,0,18">
   <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
   <Border Grid.Column="0" Background="#141E2B" CornerRadius="12" Padding="18" Margin="0,0,10,0"><StackPanel><TextBlock Text="PING INTERNET" Foreground="#91A0B4" FontSize="11" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="InternetPing" Text="—" FontSize="30" FontWeight="SemiBold"/><TextBlock Text=" ms" Foreground="#91A0B4" FontSize="13" VerticalAlignment="Bottom" Margin="5,0,0,5"/></StackPanel><TextBlock x:Name="InternetSub" Text="Cible : 1.1.1.1" Foreground="#91A0B4" FontSize="11" Margin="0,4,0,0"/></StackPanel></Border>
   <Border Grid.Column="1" Background="#141E2B" CornerRadius="12" Padding="18" Margin="5,0"><StackPanel><TextBlock Text="PING PASSERELLE" Foreground="#91A0B4" FontSize="11" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="GatewayPing" Text="—" FontSize="30" FontWeight="SemiBold"/><TextBlock Text=" ms" Foreground="#91A0B4" FontSize="13" VerticalAlignment="Bottom" Margin="5,0,0,5"/></StackPanel><TextBlock x:Name="GatewaySub" Text="Ta box / ton routeur" Foreground="#91A0B4" FontSize="11" Margin="0,4,0,0"/></StackPanel></Border>
   <Border Grid.Column="2" Background="#141E2B" CornerRadius="12" Padding="18" Margin="10,0,0,0"><StackPanel><TextBlock Text="PERTES DE PAQUETS" Foreground="#91A0B4" FontSize="11" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="LossValue" Text="—" FontSize="30" FontWeight="SemiBold"/><TextBlock Text=" %" Foreground="#91A0B4" FontSize="13" VerticalAlignment="Bottom" Margin="5,0,0,5"/></StackPanel><TextBlock x:Name="LossSub" Text="Sur les tests Internet" Foreground="#91A0B4" FontSize="11" Margin="0,4,0,0"/></StackPanel></Border>
  </Grid>
  <Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="2.1*"/><ColumnDefinition Width="1*"/></Grid.ColumnDefinitions>
   <Border Grid.Column="0" Background="#141E2B" CornerRadius="12" Padding="18" Margin="0,0,10,0"><Grid><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid Grid.Row="0"><StackPanel><TextBlock Text="Stabilité de la connexion" FontSize="16" FontWeight="SemiBold"/><TextBlock Text="Historique du ping Internet · 60 dernières mesures" Foreground="#91A0B4" FontSize="11" Margin="0,4,0,0"/></StackPanel><TextBlock x:Name="ChartScale" Text="— ms" Foreground="#91A0B4" HorizontalAlignment="Right" FontSize="11"/></Grid>
    <Border Grid.Row="1" Background="#0E1722" CornerRadius="8" Margin="0,16,0,12" Padding="8"><Canvas x:Name="PingChart" ClipToBounds="True"/></Border>
    <Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><StackPanel><TextBlock Text="MINIMUM" Foreground="#91A0B4" FontSize="10"/><TextBlock x:Name="MinPing" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,3,0,0"/></StackPanel><StackPanel Grid.Column="1"><TextBlock Text="MOYENNE" Foreground="#91A0B4" FontSize="10"/><TextBlock x:Name="AvgPing" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,3,0,0"/></StackPanel><StackPanel Grid.Column="2"><TextBlock Text="MAXIMUM" Foreground="#91A0B4" FontSize="10"/><TextBlock x:Name="MaxPing" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,3,0,0"/></StackPanel><StackPanel Grid.Column="3"><TextBlock Text="JITTER" Foreground="#91A0B4" FontSize="10"/><TextBlock x:Name="JitterValue" Text="—" FontSize="15" FontWeight="SemiBold" Margin="0,3,0,0"/></StackPanel></Grid>
   </Grid></Border>
   <Border Grid.Column="1" Background="#141E2B" CornerRadius="12" Padding="18" Margin="10,0,0,0"><StackPanel>
    <TextBlock Text="Ta connexion" FontSize="16" FontWeight="SemiBold" Margin="0,0,0,14"/>
    <TextBlock Text="CARTE RÉSEAU" Foreground="#91A0B4" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="AdapterName" Text="Détection..." FontSize="13" TextWrapping="Wrap" Margin="0,4,0,12"/>
    <TextBlock Text="VITESSE DU LIEN" Foreground="#91A0B4" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="LinkSpeed" Text="—" FontSize="13" Margin="0,4,0,12"/>
    <TextBlock Text="ADRESSE IPv4" Foreground="#91A0B4" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="IpAddress" Text="—" FontSize="13" TextWrapping="Wrap" Margin="0,4,0,12"/>
    <TextBlock Text="SERVEURS DNS" Foreground="#91A0B4" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="DnsServers" Text="—" FontSize="13" TextWrapping="Wrap" Margin="0,4,0,18"/>
    <Separator Background="#293747" Margin="0,0,0,16"/>
    <Button x:Name="StartButton" Content="Démarrer la surveillance" Foreground="#07111D" Background="#62D6A5" Padding="15,10" FontWeight="SemiBold" BorderThickness="0"/>
    <Button x:Name="StopButton" Content="Arrêter" Foreground="#E8EEF7" Background="#293747" Padding="15,10" FontWeight="SemiBold" BorderThickness="0" Margin="0,8,0,0" IsEnabled="False"/>
    <TextBlock Text="CIBLE DE TEST (IP ou domaine)" Foreground="#91A0B4" FontSize="10" FontWeight="Bold" Margin="0,16,0,4"/>
    <TextBox x:Name="TargetHost" Text="1.1.1.1" Padding="8,6" Background="#0E1722" Foreground="#E8EEF7" BorderBrush="#293747"/>
    <Button x:Name="GamingButton" Content="Activer le mode Gaming" Foreground="#E8EEF7" Background="#293747" Padding="12,8" FontWeight="SemiBold" BorderThickness="0" Margin="0,8,0,0"/>
    <Button x:Name="SpeedTestButton" Content="Tester le débit (7 Mo)" Foreground="#07111D" Background="#62D6A5" Padding="12,8" FontWeight="SemiBold" BorderThickness="0" Margin="0,8,0,0"/>
    <TextBlock x:Name="SpeedResult" Text="Test de débit non lancé" Foreground="#91A0B4" FontSize="10" TextWrapping="Wrap" Margin="0,5,0,0"/>
    <Button x:Name="ExportButton" Content="Exporter l'historique CSV" Foreground="#E8EEF7" Background="#293747" Padding="12,8" FontWeight="SemiBold" BorderThickness="0" Margin="0,8,0,0"/>
    <TextBlock x:Name="LastUpdate" Text="En attente de démarrage" Foreground="#91A0B4" FontSize="10" TextWrapping="Wrap" Margin="0,12,0,0"/>
   </StackPanel></Border>
  </Grid>
  <Grid Grid.Row="3" Margin="0,18,0,0"><TextBlock Text="LECTURE SEULE · Aucun réglage Windows modifié · ICMP peut être filtré par certains réseaux." Foreground="#748398" FontSize="10" VerticalAlignment="Center"/><TextBlock Text="BOOST INTERNET  •  BETA" Foreground="#62D6A5" FontSize="10" FontWeight="Bold" HorizontalAlignment="Right" VerticalAlignment="Center"/></Grid>
 </Grid>
</Window>
'@
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)
$script:Controls = @{}
foreach ($name in @('StatusDot','StatusText','InternetPing','InternetSub','GatewayPing','GatewaySub','LossValue','LossSub','ChartScale','PingChart','MinPing','AvgPing','MaxPing','JitterValue','AdapterName','LinkSpeed','IpAddress','DnsServers','StartButton','StopButton','TargetHost','GamingButton','SpeedTestButton','SpeedResult','ExportButton','LastUpdate')) {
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
$script:SpeedWorker = New-Object System.ComponentModel.BackgroundWorker
$script:Worker = New-Object System.ComponentModel.BackgroundWorker
$script:Timer = New-Object System.Windows.Threading.DispatcherTimer
$script:Timer.Interval = [TimeSpan]::FromSeconds(2)

function Draw-PingChart {
  $canvas = $script:Controls.PingChart
  $canvas.Children.Clear()
  $width = [Math]::Max(10,$canvas.ActualWidth)
  $height = [Math]::Max(10,$canvas.ActualHeight)
  if ($width -le 10 -or $height -le 10) { return }
  foreach ($fraction in @(0.25,0.5,0.75)) {
    $line = New-Object System.Windows.Shapes.Line
    $line.X1=0; $line.X2=$width; $line.Y1=$height*$fraction; $line.Y2=$height*$fraction
    $line.Stroke=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#263445')
    $line.StrokeThickness=1
    [void]$canvas.Children.Add($line)
  }
  $values = @($script:Samples | Where-Object {$null -ne $_.InternetMs} | ForEach-Object {[double]$_.InternetMs})
  if ($values.Count -lt 2) { return }
  $maxValue = [Math]::Max(20,(($values | Measure-Object -Maximum).Maximum*1.2))
  $points = New-Object System.Windows.Media.PointCollection
  for ($i=0;$i -lt $values.Count;$i++) {
    $x=6+(($width-12)*$i/[Math]::Max(1,($values.Count-1)))
    $y=($height-8)-(($values[$i]/$maxValue)*($height-16))
    [void]$points.Add(([System.Windows.Point]::new($x,$y)))
  }
  $polyline=New-Object System.Windows.Shapes.Polyline
  $polyline.Points=$points
  $polyline.Stroke=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#62D6A5')
  $polyline.StrokeThickness=2.5
  [void]$canvas.Children.Add($polyline)
  $script:Controls.ChartScale.Text=('Échelle : {0:N0} ms' -f $maxValue)
}

$script:Worker.add_DoWork({
  param($sender,$e)
  $gw=$e.Argument.Gateway
  $target=$e.Argument.Target
  $gaming=$e.Argument.Gaming
  $p=New-Object System.Net.NetworkInformation.Ping
  try {
    $im=$null; $is='Unavailable'
    try {$timeout=if($gaming){700}else{900};$r=$p.Send($target,$timeout);$is=[string]$r.Status;if($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success){$im=[double]$r.RoundtripTime}} catch {$is='Error'}
    $gm=$null; $gs='Unavailable'
    if($gw -and -not $gaming){try{$r=$p.Send($gw,900);$gs=[string]$r.Status;if($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success){$gm=[double]$r.RoundtripTime}}catch{$gs='Error'}}
    $e.Result=[pscustomobject]@{Time=Get-Date;Target=$target;GamingMode=[bool]$gaming;InternetMs=$im;InternetStatus=$is;GatewayMs=$gm;GatewayStatus=$gs}
  } finally {$p.Dispose()}
})
$script:Worker.add_RunWorkerCompleted({
  param($sender,$e)
  if($e.Error){$script:Controls.LastUpdate.Text="Erreur de mesure : $($e.Error.Exception.Message)";return}
  $s=$e.Result
  [void]$script:Samples.Add($s)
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
})
$script:Timer.add_Tick({if(-not $script:Worker.IsBusy){$script:Worker.RunWorkerAsync([pscustomobject]@{Gateway=$gatewayAddress;Target=$script:PingTarget;Gaming=$script:GamingMode})}})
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
    if(-not $script:Worker.IsBusy){$script:Worker.RunWorkerAsync([pscustomobject]@{Gateway=$gatewayAddress;Target=$script:PingTarget;Gaming=$script:GamingMode})}
  }
})
$c.StopButton.add_Click({
  $script:Timer.Stop()
  $c.StatusText.Text='Surveillance arrêtée'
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
    $c.StatusText.Text=if($script:Timer.IsEnabled){'Surveillance active'}else{'Surveillance arrêtée'}
  }
})
$script:SpeedWorker.add_DoWork({
  param($sender,$e)
  $e.Result=Test-BoostInternetSpeed -DownloadMegabytes 5 -UploadMegabytes 2
})
$script:SpeedWorker.add_RunWorkerCompleted({
  param($sender,$e)
  $script:Controls.SpeedTestButton.IsEnabled=$true
  if($e.Error){$script:Controls.SpeedResult.Text='Échec du test : '+$e.Error.Exception.Message;return}
  $r=$e.Result
  $script:Controls.SpeedResult.Text=("Down {0:N1} Mbps / Up {1:N1} Mbps" -f $r.DownloadMbps,$r.UploadMbps)
})
$c.SpeedTestButton.add_Click({
  if(-not $script:SpeedWorker.IsBusy){
    $c.SpeedTestButton.IsEnabled=$false
    $c.SpeedResult.Text='Test en cours... environ 7 Mo de données seront transférés.'
    $script:SpeedWorker.RunWorkerAsync()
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

$c.PingChart.add_SizeChanged({Draw-PingChart})
$window.add_Closed({$script:Timer.Stop()})
[void]$window.ShowDialog()
