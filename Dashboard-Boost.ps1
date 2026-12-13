#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
# Les pinceaux sont crees une seule fois puis reutilises (evite des centaines d'allocations par mesure).
$script:BrushCache = @{}
function Get-Brush([string]$Hex) {
  if (-not $script:BrushCache.ContainsKey($Hex)) {
    $b = [System.Windows.Media.BrushConverter]::new().ConvertFromString($Hex)
    $b.Freeze()
    $script:BrushCache[$Hex] = $b
  }
  $script:BrushCache[$Hex]
}
Import-Module (Join-Path $PSScriptRoot 'Dashboard-Tools.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'Network-Quality.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'Benchmark-History.psm1') -Force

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
   <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
   <Border Grid.Column="0" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="0,0,9,0">
    <StackPanel><TextBlock Text="PING INTERNET" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="InternetPing" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="ms" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel><TextBlock x:Name="InternetSub" Text="Cible : 1.1.1.1" Foreground="#8194AA" FontSize="10" Margin="0,4,0,0"/></StackPanel>
   </Border>
   <Border Grid.Column="1" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="5,0">
    <StackPanel><TextBlock Text="PING PASSERELLE" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="GatewayPing" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="ms" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel><TextBlock x:Name="GatewaySub" Text="Ta box / ton routeur" Foreground="#8194AA" FontSize="10" Margin="0,4,0,0"/></StackPanel>
   </Border>
   <Border Grid.Column="2" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="9,0,0,0">
    <StackPanel><TextBlock Text="PERTES DE PAQUETS" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="LossValue" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="%" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel><TextBlock x:Name="LossSub" Text="Sur les tests Internet" Foreground="#8194AA" FontSize="10" Margin="0,4,0,0"/></StackPanel>
   </Border>

    <Border Grid.Column="3" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="19" Margin="9,0,0,0">
     <StackPanel><TextBlock Text="SCORE RÉSEAU" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><StackPanel Orientation="Horizontal" Margin="0,7,0,0"><TextBlock x:Name="NetworkScoreValue" Text="—" FontSize="32" FontWeight="SemiBold"/><TextBlock Text="/100" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="5,0,0,6"/></StackPanel><TextBlock x:Name="NetworkScoreGrade" Text="En attente" Foreground="#65E0B0" FontSize="10" Margin="0,4,0,0"/><TextBlock x:Name="NetworkScoreCoverage" Text="Aucune mesure" Foreground="#8194AA" FontSize="9" Margin="0,3,0,0"/></StackPanel>
    </Border>
   <Border Grid.Column="4" Background="#142333" BorderBrush="#26384B" BorderThickness="1" CornerRadius="12" Padding="14" Margin="9,0,0,0">
    <StackPanel><TextBlock Text="DÉBIT INTERNET" Foreground="#8FA1B7" FontSize="10" FontWeight="Bold"/><TextBlock x:Name="NetworkSpeedValue" Text="— / —" FontSize="21" FontWeight="SemiBold" Margin="0,7,0,0"/><TextBlock x:Name="NetworkSpeedSub" Text="Down / Up Mbps" Foreground="#8194AA" FontSize="9" TextWrapping="Wrap" Margin="0,4,0,0"/></StackPanel>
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
       <TextBlock Text="Recommandations" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,9"/>
       <TextBlock x:Name="NetworkRecommendations" Text="Démarre la surveillance pour analyser ta connexion." Foreground="#A8B9CC" FontSize="10" TextWrapping="Wrap"/>
      </StackPanel>
     </Border>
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
       <StackPanel Orientation="Horizontal"><TextBlock Text="Test de débit en direct" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="10 SECONDES" Foreground="#5AB4FF" FontSize="9" FontWeight="Bold" VerticalAlignment="Center" Margin="9,2,0,0"/></StackPanel>
       <StackPanel Orientation="Horizontal" Margin="0,10,0,0"><TextBlock x:Name="LiveSpeedValue" Text="—" FontSize="38" FontWeight="SemiBold"/><TextBlock Text="MB/s" Foreground="#8FA1B7" FontSize="13" VerticalAlignment="Bottom" Margin="8,0,0,8"/></StackPanel>
       <TextBlock x:Name="LiveSpeedSub" Text="4 connexions en parallèle, comme les sites de speedtest. Le début du test est écarté du résultat." Foreground="#8194AA" FontSize="10" TextWrapping="Wrap" Margin="0,2,0,8"/>
       <ProgressBar x:Name="LiveSpeedProgress" Minimum="0" Maximum="10" Height="5" Foreground="#5AB4FF" Background="#1B2C3D" BorderThickness="0"/>
       <Border Background="#0A1420" BorderBrush="#203247" BorderThickness="1" CornerRadius="8" Padding="4" Margin="0,10,0,0"><Canvas x:Name="SpeedChart" Height="120" ClipToBounds="True"/></Border>
       <Button x:Name="LiveSpeedButton" Content="▶  Lancer le test de 10 s" Foreground="#07151A" Background="#5AB4FF" BorderBrush="#5AB4FF" Margin="0,11,0,0" FontWeight="Bold"/>
       <TextBlock Text="Télécharge des données de test depuis Cloudflare pendant 10 s : de quelques centaines de Mo à plus de 1 Go selon ton débit." Foreground="#687C92" FontSize="9" TextWrapping="Wrap" Margin="0,6,0,0"/>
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
       <Button x:Name="SmartDiagButton" Content="Diagnostic intelligent Wi-Fi / Ethernet / DNS" Foreground="#07151A" Background="#65E0B0" Margin="0,7,0,0" FontWeight="Bold"/>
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
foreach ($name in @('StatusDot','StatusText','InternetPing','InternetSub','GatewayPing','GatewaySub','LossValue','LossSub','SmartDiagButton','NetworkScoreValue','NetworkScoreGrade','NetworkScoreCoverage','NetworkSpeedValue','NetworkSpeedSub','NetworkRecommendations','ChartScale','PingChart','MinPing','AvgPing','MaxPing','JitterValue','AdapterName','LinkSpeed','IpAddress','DnsServers','StartButton','StopButton','TargetHost','GamingButton','SpeedTestButton','SpeedResult','ExportButton','LastUpdate','BoostButton','RevertButton','DiagButton','FollowButton','ReportButton','LiveSpeedValue','LiveSpeedSub','LiveSpeedProgress','SpeedChart','LiveSpeedButton')) {
  $script:Controls[$name] = $window.FindName($name)
}
$c = $script:Controls
# Les informations système sont chargées en arrière-plan pour afficher la fenêtre sans attendre NetAdapter/IP.
$script:GatewayAddress = $null
$c.AdapterName.Text = 'Détection en arrière-plan...'
$c.LinkSpeed.Text = '—'
$c.IpAddress.Text = '—'
$c.DnsServers.Text = '—'
$c.GatewaySub.Text = 'Détection de la passerelle...'

$script:Samples = New-Object System.Collections.ArrayList
$script:Sent = 0
$script:Lost = 0
$script:GamingMode = $false
$script:PingTarget = '1.1.1.1'
$c.InternetSub.Text = 'Cible : ' + $script:PingTarget
$script:PingBusy = $false
$script:SpeedBusy = $false
$script:LatestDownloadMbps = $null
$script:LatestUploadMbps = $null
function Update-NetworkScore {
  $values = @{}
  $validPings = @($script:Samples | Where-Object { $null -ne $_.InternetMs } | ForEach-Object { [double]$_.InternetMs })
  if ($validPings.Count -gt 0) {
    $values.LatencyMs = ($validPings | Measure-Object -Average).Average
  }
  if ($script:Samples.Count -gt 0) {
    $jitterValue = Get-BoostInternetJitter -Samples @($script:Samples)
    if ($null -ne $jitterValue) { $values.JitterMs = [double]$jitterValue }
    $windowLost = @($script:Samples | Where-Object { $_.InternetStatus -ne 'Success' }).Count
    $values.PacketLossPercent = [Math]::Round(($windowLost / [double]$script:Samples.Count) * 100, 2)
  }
  if ($null -ne $script:LatestDownloadMbps) { $values.DownloadMbps = $script:LatestDownloadMbps }
  if ($null -ne $script:LatestUploadMbps) { $values.UploadMbps = $script:LatestUploadMbps }
  if ($script:Samples.Count -gt 0) {
    $gatewayPings = @($script:Samples | Where-Object { $null -ne $_.GatewayMs } | ForEach-Object { [double]$_.GatewayMs })
    if ($gatewayPings.Count -gt 0) { $values.GatewayLatencyMs = ($gatewayPings | Measure-Object -Average).Average }
  }
  $quality = Get-BoostNetworkQuality @values
  $script:Controls.NetworkScoreValue.Text = if ($null -ne $quality.Score) { [string]$quality.Score } else { '—' }
  $script:Controls.NetworkScoreGrade.Text = $quality.Grade
  $script:Controls.NetworkScoreCoverage.Text = "$($quality.CoveragePercent)% des indicateurs · $($quality.Confidence)"
  $script:Controls.NetworkRecommendations.Text = [string]::Join("`n`n", [string[]]$quality.Recommendations)
  $script:LatestNetworkQuality = $quality
}
$script:ModulePath = Join-Path $PSScriptRoot 'Dashboard-Tools.psm1'
$script:BenchmarkModulePath = Join-Path $PSScriptRoot 'Benchmark-History.psm1'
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

# Initialisation reseau asynchrone : le dashboard peut s'afficher immediatement.
$networkBootstrap = @'
$adapter = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.HardwareInterface } | Select-Object -First 1
if (-not $adapter) { $adapter = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object Status -eq 'Up' | Select-Object -First 1 }
if (-not $adapter) {
    [pscustomobject]@{ Name = 'Aucune carte active'; Link = '—'; IPv4 = '—'; Dns = '—'; Gateway = $null }
} else {
    $ip = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex -ErrorAction SilentlyContinue
    $ipv4 = @($ip.IPv4Address | ForEach-Object { $_.IPAddress }) -join ', '
    $dns = @((Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses) -join ', '
    $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
        Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1
    [pscustomobject]@{
        Name = [string]$adapter.Name
        Link = [string]$adapter.LinkSpeed
        IPv4 = if ($ipv4) { $ipv4 } else { 'Non attribuée' }
        Dns = if ($dns) { $dns } else { 'Non disponible' }
        Gateway = if ($route) { [string]$route.NextHop } else { $null }
    }
}
'@
Start-AsyncJob -Script $networkBootstrap -Arguments @() -OnDone {
    param($result, $err)
    if ($err -or -not $result) {
        $c.AdapterName.Text = 'Détection indisponible'
        $c.GatewaySub.Text = 'Passerelle non détectée'
        return
    }
    $c.AdapterName.Text = $result.Name
    $c.LinkSpeed.Text = $result.Link
    $c.IpAddress.Text = $result.IPv4
    $c.DnsServers.Text = $result.Dns
    $script:GatewayAddress = $result.Gateway
    $c.GatewaySub.Text = if ($script:GatewayAddress) { 'Passerelle : ' + $script:GatewayAddress } else { 'Passerelle non détectée' }
}
$script:PollTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:PollTimer.Interval = [TimeSpan]::FromMilliseconds(150)
$script:PollTimer.add_Tick({
  # 1) ping asynchrone : on recupere le resultat des que les deux reponses sont la
  $t = $script:PingTasks
  if ($t -and (($null -eq $t.Net) -or $t.Net.IsCompleted) -and (($null -eq $t.Gw) -or $t.Gw.IsCompleted)) {
    $script:PingTasks = $null
    $n = Read-PingTask $t.Net
    $g = Read-PingTask $t.Gw
    Complete-PingSample ([pscustomobject]@{ Time = $t.Time; Target = $t.Target; GamingMode = [bool]$t.Gaming; InternetMs = $n.Ms; InternetStatus = $n.Status; GatewayMs = $g.Ms; GatewayStatus = $g.Status }) $null
  }
  # 2) test de debit en direct : mise a jour du compteur et du graphique
  if ($script:SpeedState -and $script:SpeedState.Running) { Update-LiveSpeedUi }
  # 3) taches de fond (test de debit court)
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

function Get-AreaBrush([string]$Hex) {
  $key = 'area:' + $Hex
  if (-not $script:BrushCache.ContainsKey($key)) {
    $col = [System.Windows.Media.ColorConverter]::ConvertFromString($Hex)
    $g = New-Object System.Windows.Media.LinearGradientBrush
    $g.StartPoint = [System.Windows.Point]::new(0,0)
    $g.EndPoint = [System.Windows.Point]::new(0,1)
    [void]$g.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(95,$col.R,$col.G,$col.B), 0))
    [void]$g.GradientStops.Add([System.Windows.Media.GradientStop]::new([System.Windows.Media.Color]::FromArgb(0,$col.R,$col.G,$col.B), 1))
    $g.Freeze()
    $script:BrushCache[$key] = $g
  }
  $script:BrushCache[$key]
}

function Add-ChartText($Canvas, [string]$Text, [double]$X, [double]$Y, $Brush, [double]$Size) {
  $t = New-Object System.Windows.Controls.TextBlock
  $t.Text = $Text; $t.Foreground = $Brush; $t.FontSize = $Size
  [System.Windows.Controls.Canvas]::SetLeft($t, $X)
  [System.Windows.Controls.Canvas]::SetTop($t, $Y)
  [void]$Canvas.Children.Add($t)
}

# Trace une serie : grille, aire degradee, courbe, pertes (barres rouges), moyenne en pointilles, derniere valeur.
# Les valeurs $null sont des mesures perdues (ping sans reponse).
function Draw-Series {
  param($Canvas, [object[]]$Values, [int]$Slots, [double]$MaxValue, [string]$Unit, [string]$Hex, [bool]$RightAligned, [string]$LeftText, [string]$RightText, [bool]$ShowAverage, [int]$Decimals)
  $Canvas.Children.Clear()
  $width = $Canvas.ActualWidth; $height = $Canvas.ActualHeight
  if ($width -le 40 -or $height -le 40) { return }
  $left = 38; $right = 12; $top = 12; $bottom = 22
  $pw = $width - $left - $right; $ph = $height - $top - $bottom
  if ($pw -le 10 -or $ph -le 10) { return }
  $muted = Get-Brush '#60758D'
  $grid = Get-Brush '#203247'
  $stroke = Get-Brush $Hex

  foreach ($f in 0,0.25,0.5,0.75,1) {
    $y = $top + $ph * $f
    $ln = New-Object System.Windows.Shapes.Line
    $ln.X1 = $left; $ln.X2 = $width - $right; $ln.Y1 = $y; $ln.Y2 = $y
    $ln.Stroke = $grid; $ln.StrokeThickness = 1
    [void]$Canvas.Children.Add($ln)
    Add-ChartText $Canvas ('{0:N0}' -f ($MaxValue * (1 - $f))) 0 ($y - 7) $muted 9
  }
  Add-ChartText $Canvas $LeftText $left ($height - 15) $muted 8
  Add-ChartText $Canvas $RightText ($width - $right - (6.2 * $RightText.Length)) ($height - 15) $muted 8

  $n = $Values.Count
  if ($n -gt $Slots) { $Values = $Values[($n - $Slots)..($n - 1)]; $n = $Slots }
  $first = if ($RightAligned) { $Slots - $n } else { 0 }
  $step = $pw / [Math]::Max(1, ($Slots - 1))
  $segs = New-Object System.Collections.ArrayList
  $seg = $null; $sum = 0.0; $cnt = 0; $lastPt = $null; $lastVal = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $x = $left + $step * ($first + $i)
    $v = $Values[$i]
    if ($null -eq $v) {
      $r = New-Object System.Windows.Shapes.Rectangle
      $r.Width = 3; $r.Height = $ph; $r.Fill = (Get-Brush '#FF6B6B'); $r.Opacity = 0.35
      [System.Windows.Controls.Canvas]::SetLeft($r, $x - 1.5); [System.Windows.Controls.Canvas]::SetTop($r, $top)
      [void]$Canvas.Children.Add($r)
      $seg = $null
      continue
    }
    $val = [double]$v; $sum += $val; $cnt++
    $y = $top + $ph - ([Math]::Min(1, $val / $MaxValue) * $ph)
    if ($null -eq $seg) { $seg = New-Object System.Collections.ArrayList; [void]$segs.Add($seg) }
    $pt = [System.Windows.Point]::new($x, $y)
    [void]$seg.Add($pt)
    $lastPt = $pt; $lastVal = $val
  }

  if ($ShowAverage -and $cnt -gt 1) {
    $avg = $sum / $cnt
    $ay = $top + $ph - ([Math]::Min(1, $avg / $MaxValue) * $ph)
    $al = New-Object System.Windows.Shapes.Line
    $al.X1 = $left; $al.X2 = $width - $right; $al.Y1 = $ay; $al.Y2 = $ay
    $al.Stroke = (Get-Brush '#8FA1B7'); $al.StrokeThickness = 1; $al.Opacity = 0.7
    $dash = New-Object System.Windows.Media.DoubleCollection; [void]$dash.Add(4); [void]$dash.Add(3)
    $al.StrokeDashArray = $dash
    [void]$Canvas.Children.Add($al)
    Add-ChartText $Canvas ('moy. {0:N0} {1}' -f $avg, $Unit) ($left + 4) ($ay - 13) (Get-Brush '#8FA1B7') 9
  }

  foreach ($s in $segs) {
    if ($s.Count -lt 2) { continue }
    $line = New-Object System.Windows.Media.PointCollection
    foreach ($p in $s) { [void]$line.Add($p) }
    $areaPts = New-Object System.Windows.Media.PointCollection
    foreach ($p in $s) { [void]$areaPts.Add($p) }
    [void]$areaPts.Add(([System.Windows.Point]::new($s[$s.Count - 1].X, $top + $ph)))
    [void]$areaPts.Add(([System.Windows.Point]::new($s[0].X, $top + $ph)))
    $area = New-Object System.Windows.Shapes.Polygon
    $area.Points = $areaPts; $area.Fill = (Get-AreaBrush $Hex)
    [void]$Canvas.Children.Add($area)
    $pl = New-Object System.Windows.Shapes.Polyline
    $pl.Points = $line; $pl.Stroke = $stroke; $pl.StrokeThickness = 2.2; $pl.StrokeLineJoin = 'Round'
    [void]$Canvas.Children.Add($pl)
  }

  if ($lastPt) {
    $m = New-Object System.Windows.Shapes.Ellipse
    $m.Width = 9; $m.Height = 9; $m.Fill = $stroke; $m.Stroke = (Get-Brush '#EAF6FF'); $m.StrokeThickness = 1.2
    [System.Windows.Controls.Canvas]::SetLeft($m, $lastPt.X - 4.5); [System.Windows.Controls.Canvas]::SetTop($m, $lastPt.Y - 4.5)
    [void]$Canvas.Children.Add($m)
    $fmt = '{0:N' + $Decimals + '} {1}'
    $label = $fmt -f $lastVal, $Unit
    $lx = [Math]::Max($left, [Math]::Min($lastPt.X - 26, $width - $right - 7 * $label.Length))
    $ly = if ($lastPt.Y -lt ($top + 24)) { $lastPt.Y + 9 } else { $lastPt.Y - 22 }
    Add-ChartText $Canvas $label $lx $ly (Get-Brush '#EAF6FF') 11
  }
}

function Draw-PingChart {
  $vals = New-Object System.Collections.ArrayList
  $max = 0.0
  foreach ($s in $script:Samples) {
    if ($null -ne $s.InternetMs) { $v = [double]$s.InternetMs; if ($v -gt $max) { $max = $v }; [void]$vals.Add($v) }
    else { [void]$vals.Add($null) }
  }
  $scale = [Math]::Max(20, [Math]::Ceiling(($max * 1.25) / 10) * 10)
  $script:Controls.ChartScale.Text = if ($max -gt 0) { 'ÉCHELLE 0–{0:N0} ms' -f $scale } else { 'EN ATTENTE' }
  Draw-Series -Canvas $script:Controls.PingChart -Values $vals.ToArray() -Slots 60 -MaxValue $scale -Unit 'ms' -Hex '#65E0B0' -RightAligned $true -LeftText 'ANCIEN' -RightText 'MAINTENANT' -ShowAverage $true -Decimals 0
}

function Draw-SpeedChart {
  $st = $script:SpeedState
  $vals = if ($st) { $st.Series.ToArray() } else { @() }
  $max = 0.0
  foreach ($v in $vals) { if ([double]$v -gt $max) { $max = [double]$v } }
  $scale = [Math]::Max(5, [Math]::Ceiling(($max * 1.25) / 5) * 5)
  Draw-Series -Canvas $script:Controls.SpeedChart -Values $vals -Slots 51 -MaxValue $scale -Unit 'MB/s' -Hex '#5AB4FF' -RightAligned $false -LeftText '0 s' -RightText '10 s' -ShowAverage $false -Decimals 1
}

# Ping asynchrone (SendPingAsync) : aucune tache de fond ni runspace a creer a chaque mesure.
$script:PingerNet = New-Object System.Net.NetworkInformation.Ping
$script:PingerGw = New-Object System.Net.NetworkInformation.Ping
$script:PingTasks = $null
function Start-PingMeasure {
  if ($script:PingBusy) { return }
  $script:PingBusy = $true
  $timeout = if ($script:GamingMode) { 700 } else { 900 }
  $t = [pscustomobject]@{ Time = Get-Date; Target = $script:PingTarget; Gaming = $script:GamingMode; Net = $null; Gw = $null }
  try { $t.Net = $script:PingerNet.SendPingAsync($script:PingTarget, $timeout) } catch { $t.Net = $null }
  if ($script:GatewayAddress -and -not $script:GamingMode) { try { $t.Gw = $script:PingerGw.SendPingAsync($script:GatewayAddress, 900) } catch { $t.Gw = $null } }
  $script:PingTasks = $t
}
function Read-PingTask($task) {
  if ($null -eq $task) { return @{ Ms = $null; Status = 'Unavailable' } }
  if ($task.IsFaulted -or $task.IsCanceled) { return @{ Ms = $null; Status = 'Error' } }
  $r = $task.Result
  $ms = $null
  if ($r.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $ms = [double]$r.RoundtripTime }
  @{ Ms = $ms; Status = [string]$r.Status }
}

# Test de debit en direct (10 s) : l'interface lit l'etat partage, rempli par le module dans un runspace.
$script:SpeedState = $null
function Update-LiveSpeedUi {
  $st = $script:SpeedState
  $now = [double]$st.NowMBps
  $script:Controls.LiveSpeedValue.Text = ('{0:N1}' -f $now)
  $script:Controls.LiveSpeedSub.Text = ('{0:N0} Mbps  ·  {1:N1} s / {2} s' -f ($now * 8), [double]$st.Elapsed, $st.Duration)
  $script:Controls.LiveSpeedProgress.Value = [Math]::Min([double]$st.Duration, [double]$st.Elapsed)
  Draw-SpeedChart
}
function Complete-LiveSpeed {
  param($err)
  $st = $script:SpeedState
  $st.Running = $false
  $script:Controls.LiveSpeedButton.Content = '▶  Lancer le test de 10 s'
  $script:Controls.LiveSpeedProgress.Value = 0
  if ($err -or $st.Error -or -not $st.Result) {
    $msg = if ($st.Error) { $st.Error } else { $err }
    $script:Controls.LiveSpeedSub.Text = 'Échec du test : ' + $msg
    return
  }
  $r = $st.Result
  $script:Controls.LiveSpeedValue.Text = ('{0:N1}' -f $r.AverageMBs)
  $script:Controls.LiveSpeedSub.Text = ('Débit soutenu · {0:N0} Mbps' -f $r.AverageMbits) + "`n" + ('Pic {0:N1} MB/s ({1:N0} Mbps) · {2:N0} Mo en {3:N1} s' -f $r.PeakMBs, $r.PeakMbits, $r.TotalMB, $r.Seconds)
  Draw-SpeedChart
}

function Complete-PingSample {
  param($s, $err)
  $script:PingBusy = $false
  if ($err -or -not $s) { $script:Controls.LastUpdate.Text = "Erreur de mesure : $err"; return }
  [void]$script:Samples.Add($s)
  while ($script:Samples.Count -gt 60) { $script:Samples.RemoveAt(0) }
  $script:Sent++
  if ($s.InternetStatus -eq 'Success') {
    $script:Controls.InternetPing.Text = ('{0:N0}' -f $s.InternetMs)
    $script:Controls.InternetPing.Foreground = Get-Brush '#62D6A5'
  } else {
    $script:Lost++
    $script:Controls.InternetPing.Text = '—'
    $script:Controls.InternetPing.Foreground = Get-Brush '#FFB36B'
  }
  if ($script:GamingMode) { $script:Controls.GatewayPing.Text = 'Mode Gaming' }
  elseif ($s.GatewayStatus -eq 'Success') {
    $script:Controls.GatewayPing.Text = ('{0:N0}' -f $s.GatewayMs)
    $script:Controls.GatewayPing.Foreground = Get-Brush '#62D6A5'
  } else {
    $script:Controls.GatewayPing.Text = '—'
    $script:Controls.GatewayPing.Foreground = Get-Brush '#FFB36B'
  }
  $loss = if ($script:Sent) { [Math]::Round(($script:Lost / $script:Sent) * 100, 1) } else { 0 }
  $script:Controls.LossValue.Text = ('{0:N1}' -f $loss)
  $script:Controls.LossSub.Text = "$($script:Lost) échec(s) sur $($script:Sent) test(s)"
  # Statistiques en une seule passe (pas de pipeline a chaque mesure)
  $min = [double]::MaxValue; $max = 0.0; $sum = 0.0; $cnt = 0
  foreach ($x in $script:Samples) {
    if ($null -ne $x.InternetMs) {
      $v = [double]$x.InternetMs
      if ($v -lt $min) { $min = $v }
      if ($v -gt $max) { $max = $v }
      $sum += $v; $cnt++
    }
  }
  if ($cnt) {
    $script:Controls.MinPing.Text = ('{0:N0} ms' -f $min)
    $script:Controls.AvgPing.Text = ('{0:N1} ms' -f ($sum / $cnt))
    $script:Controls.MaxPing.Text = ('{0:N0} ms' -f $max)
    $jitter = Get-BoostInternetJitter -Samples @($script:Samples)
    $script:Controls.JitterValue.Text = if ($null -ne $jitter) { '{0:N1} ms' -f $jitter } else { '—' }
  } else {
    $script:Controls.MinPing.Text = 'N/D'; $script:Controls.AvgPing.Text = 'N/D'; $script:Controls.MaxPing.Text = 'N/D'; $script:Controls.JitterValue.Text = 'N/D'
  }
  $script:Controls.LastUpdate.Text = ('Dernière mesure : {0}' -f $s.Time.ToString('HH:mm:ss'))
  Update-NetworkScore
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
    $c.StatusDot.Fill=(Get-Brush '#62D6A5')
    $c.StartButton.IsEnabled=$false;$c.StopButton.IsEnabled=$true
    $c.LastUpdate.Text='Collecte des premières mesures...'
    $script:Timer.Start()
    Start-PingMeasure
  }
})
$c.StopButton.add_Click({
  $script:Timer.Stop()
  $c.StatusText.Text='Prêt à démarrer'
  $c.StatusDot.Fill=(Get-Brush '#8291A5')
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
  if($err -or -not $r){
    $script:Controls.SpeedResult.Text='Échec du test : '+$err
    $script:Controls.NetworkSpeedValue.Text='N/D'
    $script:Controls.NetworkSpeedSub.Text='Test indisponible · réessaie plus tard'
    return
  }
  $result = if ($r.Result) { $r.Result } else { $r }
  $script:Controls.SpeedResult.Text=("Down {0:N1} Mbps (médiane, {1:N1}-{2:N1})`nUp {3:N1} Mbps (médiane, {4:N1}-{5:N1})`n{6} passages • historique sauvegardé" -f $result.DownloadMbps,$result.DownloadMinMbps,$result.DownloadMaxMbps,$result.UploadMbps,$result.UploadMinMbps,$result.UploadMaxMbps,$result.Runs)
  # Utilise le résultat normalisé (r.Result si le runspace renvoie un wrapper).
  $script:LatestDownloadMbps = [double]$result.DownloadMbps
  $script:LatestUploadMbps = [double]$result.UploadMbps
  $script:Controls.NetworkSpeedValue.Text = ('{0:N0} / {1:N0}' -f $result.DownloadMbps,$result.UploadMbps)
  $script:Controls.NetworkSpeedSub.Text = ('Mbps descendant / montant · {0}' -f (Get-Date -Format 'HH:mm'))
  Update-NetworkScore
}
$c.SpeedTestButton.add_Click({
  if(-not $script:SpeedBusy){
    $script:SpeedBusy=$true
    $c.SpeedTestButton.IsEnabled=$false
    $c.NetworkSpeedValue.Text='…'
    $c.NetworkSpeedSub.Text='Test en cours · 3 passages'
    $c.SpeedResult.Text='3 passages en cours... environ 39 Mo de données seront transférés.'
    Start-AsyncJob -Script 'param($m,$b) Import-Module $m -Force; Import-Module $b -Force; Invoke-BoostReliableBenchmark -Runs 3 -DownloadMegabytes 10 -UploadMegabytes 3' -Arguments @($script:ModulePath,$script:BenchmarkModulePath) -OnDone { param($r, $err) Complete-SpeedTest $r $err }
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
$c.SmartDiagButton.add_Click({ Start-ToolWindow -Script 'Diagnostic-Intelligent.ps1' })
$c.FollowButton.add_Click({ Start-ToolWindow -Script 'Suivi-Connexion.ps1' })
$c.ReportButton.add_Click({
  $desktop = [Environment]::GetFolderPath('Desktop')
  $latest = @(Get-ChildItem -LiteralPath $desktop -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Rapport-Boost-Connexion-*.html' -or $_.Name -like 'Diagnostic-Reseau-*.txt' }) | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($latest) { Start-Process -FilePath $latest.FullName }
  else { [System.Windows.MessageBox]::Show('Aucun rapport trouvé sur le Bureau. Lance d''abord un boost ou un diagnostic.','Boost Internet') | Out-Null }
})

$c.LiveSpeedButton.add_Click({
  if ($script:SpeedState -and $script:SpeedState.Running) { $script:SpeedState.Cancel = $true; return }
  $state = [hashtable]::Synchronized(@{
    Running = $true; Cancel = $false; Elapsed = 0.0; Bytes = 0L; NowMBps = 0.0; Duration = 10
    Series = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
    Result = $null; Error = $null
  })
  $script:SpeedState = $state
  $c.LiveSpeedButton.Content = '■  Arrêter le test'
  $c.LiveSpeedValue.Text = '0,0'
  $c.LiveSpeedSub.Text = 'Connexion aux serveurs de test...'
  $c.LiveSpeedProgress.Value = 0
  Draw-SpeedChart
  Start-AsyncJob -Script 'param($m,$s) Import-Module $m -Force; Invoke-BoostLiveSpeedTest -State $s -DurationSeconds 10' -Arguments @($script:ModulePath, $state) -OnDone { param($r, $err) Complete-LiveSpeed $err }
})
$c.SpeedChart.add_SizeChanged({Draw-SpeedChart})
$c.PingChart.add_SizeChanged({Draw-PingChart})
# --- Apparition progressive de l'interface (animations WPF natives, sans timer) ---
function Get-VisualDescendants {
  param([System.Windows.DependencyObject]$Parent)
  $count = [System.Windows.Media.VisualTreeHelper]::GetChildrenCount($Parent)
  for ($i = 0; $i -lt $count; $i++) {
    $child = [System.Windows.Media.VisualTreeHelper]::GetChild($Parent, $i)
    $child
    Get-VisualDescendants -Parent $child
  }
}

$window.Opacity = 0
$window.add_Loaded({
  # Fondu global court : le contenu apparaît sans bloquer le thread UI.
  $window.BeginAnimation(
    [System.Windows.UIElement]::OpacityProperty,
    ([System.Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [TimeSpan]::FromMilliseconds(240)))
  )

  # Décalage léger des cartes principales pour donner une hiérarchie visuelle.
  $index = 0
  foreach ($panel in @(Get-VisualDescendants -Parent $window | Where-Object {
    $_ -is [System.Windows.Controls.Border] -and
    $_.CornerRadius.TopLeft -ge 10 -and
    $_.Background -is [System.Windows.Media.SolidColorBrush]
  })) {
    $panel.Opacity = 0
    $panel.RenderTransform = [System.Windows.Media.TranslateTransform]::new(0.0, 9.0)
    $delay = [TimeSpan]::FromMilliseconds(35 * $index)
    $fade = [System.Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [TimeSpan]::FromMilliseconds(260))
    $fade.BeginTime = $delay
    $move = [System.Windows.Media.Animation.DoubleAnimation]::new(9.0, 0.0, [TimeSpan]::FromMilliseconds(300))
    $move.BeginTime = $delay
    $panel.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
    $panel.RenderTransform.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $move)
    $index++
  }
})
$window.add_Closed({ $script:Timer.Stop(); if ($script:SpeedState) { $script:SpeedState.Cancel = $true } })
[void]$window.ShowDialog()
