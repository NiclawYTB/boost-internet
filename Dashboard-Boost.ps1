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
 Title="Boost Internet" Height="900" Width="1380" MinHeight="720" MinWidth="1080" WindowStartupLocation="CenterScreen" Background="#090F18" Foreground="#EAF1FA" FontFamily="Segoe UI" UseLayoutRounding="True" SnapsToDevicePixels="True">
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
 <Grid Margin="22">
  <Grid.ColumnDefinitions><ColumnDefinition Width="190"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <Border Grid.Column="0" Grid.RowSpan="4" Background="#0D1723" BorderBrush="#26384B" BorderThickness="1" CornerRadius="16" Padding="14" Margin="0,0,18,0"><DockPanel LastChildFill="True"><StackPanel DockPanel.Dock="Top"><StackPanel Orientation="Horizontal" Margin="3,4,0,0"><Border Background="#173D36" CornerRadius="7" Padding="9,6"><TextBlock Text="BI" Foreground="#65E0B0" FontSize="13" FontWeight="Bold"/></Border><StackPanel Margin="10,0,0,0" VerticalAlignment="Center"><TextBlock Text="BOOST" Foreground="#EAF1FA" FontSize="12" FontWeight="Bold"/><TextBlock Text="INTERNET" Foreground="#65E0B0" FontSize="9" FontWeight="Bold"/></StackPanel></StackPanel><TextBlock Text="ESPACE DE CONTRÔLE" Foreground="#71869E" FontSize="9" FontWeight="Bold" Margin="4,30,0,10"/><Button x:Name="NavHome" Content="  ⌂   Accueil" HorizontalContentAlignment="Left" Background="#142333" Foreground="#C5D2E0" BorderBrush="#26384B" Margin="0,0,0,7"/><Button x:Name="NavOverview" Content="  ◫   Vue d’ensemble" HorizontalContentAlignment="Left" Background="#142333" Foreground="#C5D2E0" BorderBrush="#26384B" Margin="0,0,0,7"/><Button x:Name="NavNetwork" Content="  ◉   Réseau" HorizontalContentAlignment="Left" Background="#142333" Foreground="#C5D2E0" BorderBrush="#26384B" Margin="0,0,0,7"/><Button x:Name="NavTools" Content="  ⚙   Outils &amp; tests" HorizontalContentAlignment="Left" Background="#142333" Foreground="#C5D2E0" BorderBrush="#26384B" Margin="0,0,0,7"/></StackPanel><StackPanel DockPanel.Dock="Bottom" Margin="2,0,2,2"><Border Background="#142333" CornerRadius="10" Padding="11"><StackPanel><TextBlock Text="MODE LOCAL" Foreground="#65E0B0" FontSize="9" FontWeight="Bold"/><TextBlock Text="Aucune télémétrie permanente. Les mesures restent sur ton PC." Foreground="#8FA1B7" FontSize="10" TextWrapping="Wrap" Margin="0,6,0,0"/></StackPanel></Border><TextBlock Text="BOOST INTERNET  ·  BETA" Foreground="#60758D" FontSize="8" FontWeight="Bold" Margin="3,12,0,0"/></StackPanel></DockPanel></Border>
  <Grid Grid.Column="1" Grid.Row="0" Margin="0,0,0,24">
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
  <Grid Grid.Column="1" Grid.Row="1" Margin="0,0,0,18">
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
    <ContentControl x:Name="PageHost" Grid.Column="1" Grid.Row="2" ClipToBounds="True"/>
  <ScrollViewer Grid.Column="1" Grid.Row="2" Visibility="Collapsed" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
   <Grid MinHeight="470">
    <Grid.ColumnDefinitions><ColumnDefinition Width="2.05*"/><ColumnDefinition Width="1*"/></Grid.ColumnDefinitions>
    <Border x:Name="OverviewPanel" Grid.Column="0" Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="20" Margin="0,0,10,0">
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
     <Border x:Name="NetworkPanel" Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="18" Margin="10,0,0,12">
      <StackPanel>
       <StackPanel Orientation="Horizontal"><TextBlock Text="Détails réseau" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="LOCAL" Foreground="#65E0B0" FontSize="9" FontWeight="Bold" VerticalAlignment="Center" Margin="9,2,0,0"/></StackPanel>
       <TextBlock Text="CARTE RÉSEAU" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,17,0,4"/><TextBlock x:Name="AdapterName" Text="Détection..." FontSize="12" TextWrapping="Wrap"/>
       <TextBlock Text="VITESSE DU LIEN" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,13,0,4"/><TextBlock x:Name="LinkSpeed" Text="—" FontSize="12"/>
       <TextBlock Text="ADRESSE IPv4" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,13,0,4"/><TextBlock x:Name="IpAddress" Text="—" FontSize="12" TextWrapping="Wrap"/>
       <TextBlock Text="SERVEURS DNS" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,13,0,4"/><TextBlock x:Name="DnsServers" Text="—" FontSize="12" TextWrapping="Wrap"/>
       <Button x:Name="RefreshNetworkButton" Content="Actualiser les informations réseau" Foreground="#DCE6F1" Background="#26384B" Margin="0,14,0,0"/>
       <TextBlock x:Name="NetworkRefreshStatus" Text="Informations locales détectées au démarrage." Foreground="#8194AA" FontSize="10" TextWrapping="Wrap" Margin="0,7,0,0"/>
      </StackPanel>
     </Border>
     <Border x:Name="ToolsPanel" Background="#121D2B" BorderBrush="#26384B" BorderThickness="1" CornerRadius="14" Padding="18" Margin="10,0,0,12">
      <StackPanel>
       <TextBlock Text="Outils de diagnostic" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,13"/>
       <TextBlock Text="CIBLE À TESTER" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,0,0,5"/>
       <TextBox x:Name="TargetHost" Text="1.1.1.1"/>
       <TextBlock Text="FRÉQUENCE DE MESURE" Foreground="#8194AA" FontSize="9" FontWeight="Bold" Margin="0,12,0,5"/>
       <ComboBox x:Name="IntervalSelector" SelectedIndex="1" Background="#0A1420" Foreground="#EAF1FA" BorderBrush="#304258" Padding="7,5">
        <ComboBoxItem Content="1 seconde" Tag="1" Background="#0A1420" Foreground="#EAF1FA"/>
        <ComboBoxItem Content="2 secondes" Tag="2" Background="#0A1420" Foreground="#EAF1FA"/>
        <ComboBoxItem Content="5 secondes" Tag="5" Background="#0A1420" Foreground="#EAF1FA"/>
       </ComboBox>
       <Button x:Name="StartButton" Content="▶  Démarrer la surveillance" Foreground="#07151A" Background="#65E0B0" BorderBrush="#65E0B0" Margin="0,11,0,0" FontWeight="Bold"/>
       <Button x:Name="StopButton" Content="Arrêter la surveillance" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0" IsEnabled="False"/>
       <Button x:Name="GamingButton" Content="Activer le mode Gaming" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
       <Separator Background="#2A3B4E" Margin="0,15,0,13"/>
       <TextBlock Text="TEST DE DÉBIT" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/>
       <Button x:Name="SpeedTestButton" Content="Mesurer le débit (7 Mo)" Foreground="#07151A" Background="#65E0B0" BorderBrush="#65E0B0" Margin="0,7,0,0" FontWeight="Bold"/>
       <TextBlock x:Name="SpeedResult" Text="Test non lancé" Foreground="#A8B9CC" FontSize="10" TextWrapping="Wrap" Margin="0,7,0,0"/>
       <Border Background="#0D1723" BorderBrush="#26384B" BorderThickness="1" CornerRadius="10" Padding="12" Margin="0,12,0,0">
        <StackPanel>
         <StackPanel Orientation="Horizontal"><TextBlock Text="DÉBIT EN DIRECT" FontSize="10" FontWeight="Bold"/><TextBlock Text="10 SECONDES" Foreground="#5AB4FF" FontSize="9" FontWeight="Bold" Margin="9,1,0,0"/></StackPanel>
         <StackPanel Orientation="Horizontal" Margin="0,8,0,0"><TextBlock x:Name="LiveSpeedValue" Text="—" FontSize="30" FontWeight="SemiBold"/><TextBlock Text="MB/s" Foreground="#8FA1B7" FontSize="12" VerticalAlignment="Bottom" Margin="7,0,0,6"/></StackPanel>
         <TextBlock x:Name="LiveSpeedSub" Text="Débit instantané · maximum 250 Mo transférés." Foreground="#8194AA" FontSize="10" TextWrapping="Wrap" Margin="0,3,0,8"/>
         <ProgressBar x:Name="LiveSpeedProgress" Minimum="0" Maximum="10" Height="5" Foreground="#5AB4FF" Background="#1B2C3D" BorderThickness="0"/>
         <Border Background="#0A1420" BorderBrush="#203247" BorderThickness="1" CornerRadius="8" Padding="4" Margin="0,9,0,0"><Canvas x:Name="SpeedChart" Height="95" ClipToBounds="True"/></Border>
         <Button x:Name="LiveSpeedButton" Content="▶  Lancer le test en direct" Foreground="#07151A" Background="#5AB4FF" BorderBrush="#5AB4FF" Margin="0,10,0,0" FontWeight="Bold"/>
        </StackPanel>
       </Border>
       <Button x:Name="DiagnosticsButton" Content="Vérifier DNS et HTTPS" Foreground="#DCE6F1" Background="#26384B" Margin="0,12,0,0"/>
       <TextBlock x:Name="DiagnosticsResult" Text="Diagnostic DNS / HTTPS non lancé" Foreground="#A8B9CC" FontSize="10" TextWrapping="Wrap" Margin="0,7,0,0"/>
       <Button x:Name="HtmlReportButton" Content="Générer un rapport HTML" Foreground="#DCE6F1" Background="#26384B" Margin="0,10,0,0"/>
       <Separator Background="#2A3B4E" Margin="0,14,0,12"/>
       <TextBlock Text="OPTIMISATION" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/>
       <Button x:Name="BoostButton" Content="⚡  Booster ma connexion" Foreground="#07151A" Background="#65E0B0" BorderBrush="#65E0B0" FontWeight="Bold" Margin="0,8,0,0"/>
       <TextBlock Text="Demande les droits administrateur · réglages réversibles" Foreground="#8194AA" FontSize="9" TextWrapping="Wrap" Margin="2,4,0,0"/>
       <Button x:Name="RevertButton" Content="Annuler les réglages" Foreground="#DCE6F1" Background="#26384B" Margin="0,8,0,0"/>
       <Separator Background="#2A3B4E" Margin="0,14,0,12"/>
       <TextBlock Text="OUTILS COMPLÉMENTAIRES" Foreground="#8194AA" FontSize="9" FontWeight="Bold"/>
       <Button x:Name="DiagButton" Content="Diagnostic réseau complet" Foreground="#DCE6F1" Background="#26384B" Margin="0,8,0,0"/>
       <Button x:Name="FollowButton" Content="Suivi de stabilité (1 min)" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
       <Button x:Name="ReportButton" Content="Ouvrir le dernier rapport" Foreground="#DCE6F1" Background="#26384B" Margin="0,7,0,0"/>
       <Button x:Name="CopySummaryButton" Content="Copier le résumé réseau" Foreground="#DCE6F1" Background="#26384B" Margin="0,8,0,0"/>
       <Button x:Name="ClearHistoryButton" Content="Effacer les mesures de la session" Foreground="#DCE6F1" Background="#26384B" Margin="0,8,0,0"/>
       <Button x:Name="ExportButton" Content="Exporter l'historique CSV" Foreground="#DCE6F1" Background="#26384B" Margin="0,12,0,0"/>
       <TextBlock x:Name="LastUpdate" Text="Prêt · Démarre la surveillance pour collecter des mesures." Foreground="#8194AA" FontSize="10" TextWrapping="Wrap" Margin="0,12,0,0"/>
      </StackPanel>
     </Border>
    </StackPanel>
   </Grid>
  </ScrollViewer>
  <Grid Grid.Column="1" Grid.Row="3" Margin="0,17,0,0"><TextBlock Text="LECTURE SEULE  ·  Aucun réglage Windows modifié  ·  ICMP peut être filtré." Foreground="#687C92" FontSize="9" VerticalAlignment="Center"/><TextBlock Text="BOOST INTERNET  /  BETA" Foreground="#65E0B0" FontSize="9" FontWeight="Bold" HorizontalAlignment="Right" VerticalAlignment="Center"/></Grid>
 </Grid>
</Window>
'@
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [System.Windows.Markup.XamlReader]::Load($reader)
$script:Controls = @{}
foreach ($name in @('NavHome','NavOverview','NavNetwork','NavTools','PageHost','OverviewPanel','NetworkPanel','ToolsPanel','StatusDot','StatusText','InternetPing','InternetSub','GatewayPing','GatewaySub','LossValue','LossSub','ChartScale','PingChart','MinPing','AvgPing','MaxPing','JitterValue','AdapterName','LinkSpeed','IpAddress','DnsServers','RefreshNetworkButton','NetworkRefreshStatus','StartButton','StopButton','TargetHost','IntervalSelector','GamingButton','SpeedTestButton','SpeedResult','DiagnosticsButton','DiagnosticsResult','LiveSpeedValue','LiveSpeedSub','LiveSpeedProgress','SpeedChart','LiveSpeedButton','HtmlReportButton','BoostButton','RevertButton','DiagButton','FollowButton','ReportButton','CopySummaryButton','ClearHistoryButton','ExportButton','LastUpdate')) {
  $script:Controls[$name] = $window.FindName($name)
}
$c = $script:Controls
# Chaque écran possède son propre conteneur. Les panneaux XAML existants sont déplacés
# dans ces conteneurs pour éviter qu'ils restent empilés sur une seule page.
$overviewParent = $c.OverviewPanel.Parent
$networkParent = $c.NetworkPanel.Parent
$toolsParent = $c.ToolsPanel.Parent
[void]$overviewParent.Children.Remove($c.OverviewPanel)
[void]$networkParent.Children.Remove($c.NetworkPanel)
[void]$toolsParent.Children.Remove($c.ToolsPanel)

$script:Pages = @{}
function New-DashboardPage {
  param([string]$Title,[string]$Subtitle)
  $root = New-Object System.Windows.Controls.StackPanel
  $root.Margin = '4,4,14,4'
  $heading = New-Object System.Windows.Controls.TextBlock
  $heading.Text = $Title; $heading.FontSize = 23; $heading.FontWeight = 'SemiBold'
  $root.Children.Add($heading) | Out-Null
  $sub = New-Object System.Windows.Controls.TextBlock
  $sub.Text = $Subtitle; $sub.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8FA1B7')
  $sub.FontSize = 11; $sub.Margin = '0,5,0,18'
  $root.Children.Add($sub) | Out-Null
  return $root
}
$home = New-DashboardPage 'Bienvenue sur Boost Internet' 'Un diagnostic clair de ta connexion, sans modifier les réglages Windows.'
$hero = New-Object System.Windows.Controls.Border
$hero.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#121D2B')
$hero.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#2A4B49')
$hero.BorderThickness = '1'; $hero.CornerRadius = '14'; $hero.Padding = '24'; $hero.Margin = '0,0,0,14'
$heroGrid = New-Object System.Windows.Controls.Grid
$heroGrid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition)) | Out-Null
$heroGrid.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{Width='220'})) | Out-Null
$heroText = New-Object System.Windows.Controls.StackPanel
$heroTitle = New-Object System.Windows.Controls.TextBlock
$heroTitle.Text = 'Prêt à faire le point sur ton réseau ?'; $heroTitle.FontSize = 20; $heroTitle.FontWeight = 'SemiBold'
$heroDescription = New-Object System.Windows.Controls.TextBlock
$heroDescription.Text = 'Lance une série de mesures pour évaluer la latence, la stabilité et les pertes de paquets.'
$heroDescription.TextWrapping = 'Wrap'; $heroDescription.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8FA1B7'); $heroDescription.Margin = '0,9,16,0'
$heroText.Children.Add($heroTitle) | Out-Null; $heroText.Children.Add($heroDescription) | Out-Null
$script:OptimizeButton = New-Object System.Windows.Controls.Button
$script:OptimizeButton.Content = '▶  Optimiser maintenant'
$script:OptimizeButton.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#65E0B0')
$script:OptimizeButton.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#07151A')
$script:OptimizeButton.BorderBrush = $script:OptimizeButton.Background
$script:OptimizeButton.FontWeight = 'Bold'; $script:OptimizeButton.FontSize = 13
$script:OptimizeButton.Padding = '18,16'; $script:OptimizeButton.VerticalAlignment = 'Center'
[System.Windows.Controls.Grid]::SetColumn($heroText,0)
[System.Windows.Controls.Grid]::SetColumn($script:OptimizeButton,1)
$heroGrid.Children.Add($heroText) | Out-Null; $heroGrid.Children.Add($script:OptimizeButton) | Out-Null
$hero.Child = $heroGrid; $home.Children.Add($hero) | Out-Null

# Indicateurs rapides de la session, mis à jour à chaque mesure.
$homeMetrics = New-Object System.Windows.Controls.Grid
$homeMetrics.Margin = '0,0,0,14'
for($i=0;$i -lt 4;$i++) { $homeMetrics.ColumnDefinitions.Add((New-Object System.Windows.Controls.ColumnDefinition -Property @{Width='*'})) | Out-Null }
function New-HomeMetricCard {
  param([string]$Title,[string]$Initial,[string]$Hint)
  $card = New-Object System.Windows.Controls.Border
  $card.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#121D2B')
  $card.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#26384B')
  $card.BorderThickness = '1'; $card.CornerRadius = '11'; $card.Padding = '13'; $card.Margin = '0,0,9,0'
  $stack = New-Object System.Windows.Controls.StackPanel
  $titleBlock = New-Object System.Windows.Controls.TextBlock
  $titleBlock.Text = $Title; $titleBlock.FontSize = 9; $titleBlock.FontWeight = 'Bold'
  $titleBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8194AA')
  $valueBlock = New-Object System.Windows.Controls.TextBlock
  $valueBlock.Text = $Initial; $valueBlock.FontSize = 23; $valueBlock.FontWeight = 'SemiBold'
  $valueBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#E8F0F8')
  $valueBlock.Margin = '0,6,0,2'
  $hintBlock = New-Object System.Windows.Controls.TextBlock
  $hintBlock.Text = $Hint; $hintBlock.FontSize = 9; $hintBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#71859B')
  $stack.Children.Add($titleBlock) | Out-Null; $stack.Children.Add($valueBlock) | Out-Null; $stack.Children.Add($hintBlock) | Out-Null
  $card.Child = $stack
  return [pscustomobject]@{Card=$card;Value=$valueBlock;Hint=$hintBlock}
}
$script:HomeMetricPing = New-HomeMetricCard 'PING MOYEN' '—' 'En attente de mesures'
$script:HomeMetricLoss = New-HomeMetricCard 'PERTES DE PAQUETS' '—' 'Sur les 30 dernières mesures'
$script:HomeMetricGateway = New-HomeMetricCard 'PASSERELLE' '—' 'Latence locale'
$script:HomeMetricSamples = New-HomeMetricCard 'MESURES' '0' 'Dans cette session'
$homeCards = @($script:HomeMetricPing,$script:HomeMetricLoss,$script:HomeMetricGateway,$script:HomeMetricSamples)
for($i=0;$i -lt $homeCards.Count;$i++) {
  [System.Windows.Controls.Grid]::SetColumn($homeCards[$i].Card,$i)
  $homeMetrics.Children.Add($homeCards[$i].Card) | Out-Null
}
$home.Children.Add($homeMetrics) | Out-Null

$scoreCard = New-Object System.Windows.Controls.Border
$scoreCard.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#121D2B')
$scoreCard.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#26384B')
$scoreCard.BorderThickness = '1'; $scoreCard.CornerRadius = '14'; $scoreCard.Padding = '22'; $scoreCard.Margin = '0,0,0,14'
$scoreLayout = New-Object System.Windows.Controls.StackPanel
$scoreHeading = New-Object System.Windows.Controls.TextBlock
$scoreHeading.Text = 'SCORE DE QUALITÉ RÉSEAU'; $scoreHeading.FontSize = 10; $scoreHeading.FontWeight = 'Bold'
$scoreHeading.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8FA1B7')
$script:ScoreValue = New-Object System.Windows.Controls.TextBlock
$script:ScoreValue.Text = '— / 100'; $script:ScoreValue.FontSize = 42; $script:ScoreValue.FontWeight = 'SemiBold'; $script:ScoreValue.Margin = '0,8,0,0'
$script:ScoreDescription = New-Object System.Windows.Controls.TextBlock
$script:ScoreDescription.Text = 'En attente de mesures — lance le diagnostic pour calculer ton score.'
$script:ScoreDescription.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8FA1B7')
$script:ScoreDescription.TextWrapping = 'Wrap'; $script:ScoreDescription.Margin = '0,5,0,0'
$script:ScoreBreakdown = New-Object System.Windows.Controls.TextBlock
$script:ScoreBreakdown.Text = 'Latence : — / 40 · Jitter : — / 30 · Pertes : — / 30'
$script:ScoreBreakdown.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#B7C7D8')
$script:ScoreBreakdown.FontSize = 10; $script:ScoreBreakdown.Margin = '0,12,0,0'
$script:ScoreAdvice = New-Object System.Windows.Controls.TextBlock
$script:ScoreAdvice.Text = 'Les conseils apparaîtront après les premières mesures.'
$script:ScoreAdvice.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#65E0B0')
$script:ScoreAdvice.FontSize = 10; $script:ScoreAdvice.TextWrapping = 'Wrap'; $script:ScoreAdvice.Margin = '0,7,0,0'
$scoreBar = New-Object System.Windows.Controls.ProgressBar
$scoreBar.Minimum = 0; $scoreBar.Maximum = 100; $scoreBar.Height = 9; $scoreBar.Margin = '0,16,0,0'
$scoreBar.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#65E0B0')
$script:ScoreBar = $scoreBar
$scoreLayout.Children.Add($scoreHeading) | Out-Null; $scoreLayout.Children.Add($script:ScoreValue) | Out-Null
$scoreLayout.Children.Add($script:ScoreDescription) | Out-Null
$scoreLayout.Children.Add($script:ScoreBreakdown) | Out-Null; $scoreLayout.Children.Add($script:ScoreAdvice) | Out-Null
$scoreLayout.Children.Add($scoreBar) | Out-Null
$scoreCard.Child = $scoreLayout; $home.Children.Add($scoreCard) | Out-Null

$homeInfo = New-Object System.Windows.Controls.TextBlock
$homeInfo.Text = 'Le score est calculé localement à partir des mesures récentes. Il reste indisponible tant que les données sont insuffisantes. Le bouton lance un diagnostic : aucun paramètre système n''est changé.'
$homeInfo.TextWrapping = 'Wrap'; $homeInfo.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#8194AA'); $homeInfo.Margin = '3,4,10,0'
$home.Children.Add($homeInfo) | Out-Null

$overviewPage = New-DashboardPage 'Vue d''ensemble' 'Historique et stabilité de la connexion.'
$networkPage = New-DashboardPage 'Réseau' 'Informations détectées sur ta connexion locale.'
$toolsPage = New-DashboardPage 'Outils & tests' 'Lance des mesures complémentaires et exporte les résultats.'
$c.OverviewPanel.Margin = '0,0,10,0'; $c.OverviewPanel.HorizontalAlignment = 'Stretch'
$c.NetworkPanel.Margin = '0,0,10,12'; $c.NetworkPanel.HorizontalAlignment = 'Stretch'
$c.ToolsPanel.Margin = '0,0,10,12'; $c.ToolsPanel.HorizontalAlignment = 'Stretch'
$overviewPage.Children.Add($c.OverviewPanel) | Out-Null
$networkPage.Children.Add($c.NetworkPanel) | Out-Null
$toolsPage.Children.Add($c.ToolsPanel) | Out-Null
$script:Pages['Home'] = $home
$script:Pages['Overview'] = $overviewPage
$script:Pages['Network'] = $networkPage
$script:Pages['Tools'] = $toolsPage

function Show-DashboardPage {
  param([string]$Name)
  if (-not $script:Pages.ContainsKey($Name)) { return }
  $page = $script:Pages[$Name]
  $pageScroll = New-Object System.Windows.Controls.ScrollViewer
  $pageScroll.VerticalScrollBarVisibility = 'Auto'
  $pageScroll.HorizontalScrollBarVisibility = 'Disabled'
  $pageScroll.Content = $page
  $c.PageHost.Content = $pageScroll
  $page.Opacity = 0
  $fade = New-Object System.Windows.Media.Animation.DoubleAnimation
  $fade.From = 0; $fade.To = 1; $fade.Duration = [TimeSpan]::FromMilliseconds(190)
  $page.BeginAnimation([System.Windows.UIElement]::OpacityProperty,$fade)
  $active = switch($Name) { 'Home' {$c.NavHome} 'Overview' {$c.NavOverview} 'Network' {$c.NavNetwork} 'Tools' {$c.NavTools} }
  foreach($button in @($c.NavHome,$c.NavOverview,$c.NavNetwork,$c.NavTools)) {
    $button.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#142333')
    $button.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#C5D2E0')
    $button.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#26384B')
  }
  $active.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#173D36')
  $active.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#65E0B0')
  $active.BorderBrush = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#285B4F')
}
$c.NavHome.add_Click({ Show-DashboardPage 'Home' })
$c.NavOverview.add_Click({ Show-DashboardPage 'Overview' })
$c.NavNetwork.add_Click({ Show-DashboardPage 'Network' })
$c.NavTools.add_Click({ Show-DashboardPage 'Tools' })
$script:OptimizeButton.add_Click({
  Show-DashboardPage 'Tools'
  if (-not $script:Timer.IsEnabled) { $c.StartButton.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent)) }
  $c.LastUpdate.Text = 'Diagnostic lancé : collecte des mesures pour établir le score réseau.'
})
Show-DashboardPage 'Home'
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
$script:DiagnosticsWorker = New-Object System.ComponentModel.BackgroundWorker
$script:LiveSpeedWorker = New-Object System.ComponentModel.BackgroundWorker
$script:LiveSpeedState = $null
$script:LiveSpeedUiTimer = New-Object System.Windows.Threading.DispatcherTimer
$script:LiveSpeedUiTimer.Interval = [TimeSpan]::FromMilliseconds(200)
$script:Worker = New-Object System.ComponentModel.BackgroundWorker
$script:Timer = New-Object System.Windows.Threading.DispatcherTimer
$script:Timer.Interval = [TimeSpan]::FromSeconds(2)
$script:SamplingIntervalSeconds = 2
$c.IntervalSelector.add_SelectionChanged({
  if(-not $script:GamingMode -and $c.IntervalSelector.SelectedItem) {
    $script:SamplingIntervalSeconds = [int]$c.IntervalSelector.SelectedItem.Tag
    $script:Timer.Interval = [TimeSpan]::FromSeconds($script:SamplingIntervalSeconds)
  }
})

function Draw-SpeedChart {
  $canvas = $script:Controls.SpeedChart
  if(-not $canvas) { return }
  $canvas.Children.Clear()
  $width = $canvas.ActualWidth
  $height = $canvas.ActualHeight
  if($width -lt 40 -or $height -lt 30) { return }
  $values = if($script:LiveSpeedState){@($script:LiveSpeedState.Series)}else{@()}
  $maxValue = 5.0
  if($values.Count -gt 0) {
    $maximum = [double](($values | Measure-Object -Maximum).Maximum)
    $maxValue = [Math]::Max(5,[Math]::Ceiling($maximum*1.2))
  }
  $muted = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#60758D')
  $grid = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#203247')
  foreach($fraction in @(0,0.5,1)) {
    $y = 7 + (($height-18)*$fraction)
    $line = New-Object System.Windows.Shapes.Line
    $line.X1=5;$line.X2=$width-5;$line.Y1=$y;$line.Y2=$y
    $line.Stroke=$grid;$line.StrokeThickness=1
    [void]$canvas.Children.Add($line)
  }
  if($values.Count -lt 2) { return }
  $points = New-Object System.Windows.Media.PointCollection
  for($i=0;$i -lt $values.Count;$i++) {
    $x = 5 + (($width-10)*$i/[Math]::Max(1,($values.Count-1)))
    $y = ($height-7) - ([Math]::Min(1,([double]$values[$i]/$maxValue))*($height-14))
    [void]$points.Add([System.Windows.Point]::new($x,$y))
  }
  $line = New-Object System.Windows.Shapes.Polyline
  $line.Points=$points
  $line.Stroke=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#5AB4FF')
  $line.StrokeThickness=2.2
  $line.StrokeLineJoin='Round'
  [void]$canvas.Children.Add($line)
}
function Update-LiveSpeedUi {
  $state = $script:LiveSpeedState
  if(-not $state) { return }
  $c.LiveSpeedValue.Text = ('{0:N1}' -f [double]$state.NowMBps)
  $c.LiveSpeedSub.Text = ('{0:N0} Mbps · {1:N1} s / 10 s · {2:N1} Mo' -f ([double]$state.NowMBps*8),[double]$state.Elapsed,([double]$state.Bytes/1e6))
  $c.LiveSpeedProgress.Value = [Math]::Min(10,[double]$state.Elapsed)
  Draw-SpeedChart
}
$script:LiveSpeedUiTimer.add_Tick({ Update-LiveSpeedUi })
$script:LiveSpeedWorker.add_DoWork({
  param($sender,$e)
  Import-Module $e.Argument.ModulePath -Force
  Invoke-BoostLiveSpeedTest -State $e.Argument.State -DurationSeconds 10 -MaxBytes 250MB
  $e.Result = $e.Argument.State
})
$script:LiveSpeedWorker.add_RunWorkerCompleted({
  param($sender,$e)
  $script:LiveSpeedUiTimer.Stop()
  $c.LiveSpeedButton.IsEnabled = $true
  $c.LiveSpeedButton.Content = '▶  Lancer le test en direct'
  $c.LiveSpeedProgress.Value = 0
  if($e.Error -or ($script:LiveSpeedState -and $script:LiveSpeedState.Error)) {
    $message = if($e.Error){$e.Error.Exception.Message}else{$script:LiveSpeedState.Error}
    $c.LiveSpeedSub.Text = 'Échec du test : ' + $message
    return
  }
  $result = $script:LiveSpeedState.Result
  if(-not $result) {
    $c.LiveSpeedSub.Text = 'Test terminé sans données exploitables.'
    return
  }
  $c.LiveSpeedValue.Text = ('{0:N1}' -f $result.AverageMBs)
  $c.LiveSpeedSub.Text = ('Débit moyen {0:N1} MB/s ({1:N0} Mbps) · pic {2:N1} MB/s · {3:N1} Mo transférés.' -f $result.AverageMBs,$result.AverageMbits,$result.PeakMBs,$result.TotalMB)
  Draw-SpeedChart
})
$c.LiveSpeedButton.add_Click({
  if($script:LiveSpeedWorker.IsBusy) {
    $script:LiveSpeedState.Cancel = $true
    $c.LiveSpeedButton.IsEnabled = $false
    $c.LiveSpeedSub.Text = 'Arrêt du test en cours...'
    return
  }
  $state = [hashtable]::Synchronized(@{
    Running=$true;Cancel=$false;Elapsed=0.0;Bytes=0L;NowMBps=0.0;Duration=10
    Series=[System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
    Result=$null;Error=$null
  })
  $script:LiveSpeedState = $state
  $c.LiveSpeedValue.Text = '0,0'
  $c.LiveSpeedSub.Text = 'Connexion aux serveurs de test... plafond 250 Mo.'
  $c.LiveSpeedProgress.Value = 0
  $c.LiveSpeedButton.Content = '■  Arrêter le test'
  Draw-SpeedChart
  $script:LiveSpeedUiTimer.Start()
  $script:LiveSpeedWorker.RunWorkerAsync([pscustomobject]@{ModulePath=(Join-Path $PSScriptRoot 'Dashboard-Tools.psm1');State=$state})
})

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

function Update-HomeMetrics {
  $recent = @($script:Samples | Select-Object -Last 30)
  $validPing = @($recent | Where-Object {$_.InternetStatus -eq 'Success' -and $null -ne $_.InternetMs} | ForEach-Object {[double]$_.InternetMs})
  if($validPing.Count) {
    $avg = ($validPing | Measure-Object -Average).Average
    $script:HomeMetricPing.Value.Text = ('{0:N1} ms' -f $avg)
    $script:HomeMetricPing.Hint.Text = ('{0} réponses · {1} dernières mesures' -f $validPing.Count,$recent.Count)
    $script:HomeMetricPing.Value.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if($avg -lt 50){'#65E0B0'}elseif($avg -lt 100){'#F3C969'}else{'#FFB36B'}))
  } else {
    $script:HomeMetricPing.Value.Text = 'N/D'
    $script:HomeMetricPing.Hint.Text = 'Aucune réponse ICMP'
  }
  if($recent.Count) {
    $failed = @($recent | Where-Object {$_.InternetStatus -ne 'Success'}).Count
    $lossPct = [Math]::Round(($failed / $recent.Count)*100,1)
    $script:HomeMetricLoss.Value.Text = ('{0:N1} %' -f $lossPct)
    $script:HomeMetricLoss.Hint.Text = ('{0} échec(s) / {1} mesures' -f $failed,$recent.Count)
    $script:HomeMetricLoss.Value.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if($lossPct -lt 1){'#65E0B0'}elseif($lossPct -lt 5){'#F3C969'}else{'#FFB36B'}))
  } else {
    $script:HomeMetricLoss.Value.Text = '—'
    $script:HomeMetricLoss.Hint.Text = 'Sur les 30 dernières mesures'
  }
  $gatewaySamples = @($recent | Where-Object {$_.GatewayStatus -eq 'Success' -and $null -ne $_.GatewayMs} | ForEach-Object {[double]$_.GatewayMs})
  if($gatewaySamples.Count) {
    $gatewayAvg = ($gatewaySamples | Measure-Object -Average).Average
    $script:HomeMetricGateway.Value.Text = ('{0:N1} ms' -f $gatewayAvg)
    $script:HomeMetricGateway.Hint.Text = 'Moyenne vers la box / routeur'
  } else {
    $script:HomeMetricGateway.Value.Text = '—'
    $script:HomeMetricGateway.Hint.Text = 'Non mesurée ou indisponible'
  }
  $script:HomeMetricSamples.Value.Text = [string]$script:Samples.Count
  $script:HomeMetricSamples.Hint.Text = ('{0} mesure(s) au total dans la session' -f $script:Sent)
}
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
  # Le calcul est centralisé dans le module pour être couvert par les tests unitaires.
  if ($script:Sent -ge 5) {
    $scoreResult = Get-BoostInternetQualityScore -Samples @($script:Samples)
    if ($null -ne $scoreResult.Score) {
      $script:ScoreValue.Text = "$($scoreResult.Score) / 100"
      $script:ScoreBar.Value = $scoreResult.Score
      $script:ScoreDescription.Text = "$($scoreResult.Rating) · cible $script:PingTarget · ping $($scoreResult.AverageMs) ms · jitter $($scoreResult.JitterMs) ms · pertes $($scoreResult.LossPercent) %."
      $script:ScoreBreakdown.Text = ('Latence : {0:N0}/40 · Jitter : {1:N0}/30 · Pertes : {2:N0}/30' -f $scoreResult.LatencyPoints,$scoreResult.JitterPoints,$scoreResult.LossPoints)
      if($scoreResult.ScoreCap -lt 100) { $script:ScoreBreakdown.Text += " · plafond pertes $($scoreResult.ScoreCap)/100" }
      $script:ScoreAdvice.Text = $scoreResult.Advice
    } else {
      $script:ScoreValue.Text = 'N/D'
      $script:ScoreBar.Value = 0
      $script:ScoreDescription.Text = 'Pas assez de réponses ICMP pour calculer un score fiable.'
      $script:ScoreBreakdown.Text = 'Latence : N/D · Jitter : N/D · Pertes : N/D'
      $script:ScoreAdvice.Text = $scoreResult.Advice
    }
  }
  Update-HomeMetrics
  Draw-PingChart
})
$script:Timer.add_Tick({if(-not $script:Worker.IsBusy){$script:Worker.RunWorkerAsync([pscustomobject]@{Gateway=$gatewayAddress;Target=$script:PingTarget;Gaming=$script:GamingMode})}})
$c.StartButton.add_Click({
  if(-not $script:Timer.IsEnabled){
    $candidate=$c.TargetHost.Text.Trim()
    if([string]::IsNullOrWhiteSpace($candidate) -or $candidate -match '\s'){[System.Windows.MessageBox]::Show('Entre une adresse IP ou un nom de domaine valide.','Boost Internet') | Out-Null;return}
    $script:PingTarget=$candidate;$c.InternetSub.Text='Cible : '+$script:PingTarget
    $script:Samples.Clear();$script:Sent=0;$script:Lost=0;Update-HomeMetrics
    $script:ScoreValue.Text='— / 100';$script:ScoreBar.Value=0
    $script:ScoreDescription.Text='Collecte en cours — le score sera calculé après plusieurs mesures.'
    $script:ScoreBreakdown.Text='Latence : — / 40 · Jitter : — / 30 · Pertes : — / 30'
    $script:ScoreAdvice.Text='Attends quelques mesures pour obtenir un conseil.'
    $c.LossValue.Text='—';$c.LossSub.Text='Collecte en cours'
    $c.MinPing.Text='—';$c.AvgPing.Text='—';$c.MaxPing.Text='—';$c.JitterValue.Text='—'
    $c.ChartScale.Text='En attente'
    $c.StatusText.Text='Surveillance active'
    $c.StatusDot.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#62D6A5')
    $c.StartButton.IsEnabled=$false;$c.StopButton.IsEnabled=$true;$script:OptimizeButton.Content='●  Diagnostic en cours';$script:OptimizeButton.IsEnabled=$false
    $c.LastUpdate.Text='Collecte des premières mesures...'
    $script:Timer.Start()
    if(-not $script:Worker.IsBusy){$script:Worker.RunWorkerAsync([pscustomobject]@{Gateway=$gatewayAddress;Target=$script:PingTarget;Gaming=$script:GamingMode})}
  }
})
$c.StopButton.add_Click({
  $script:Timer.Stop()
  $c.StatusText.Text='Prêt à démarrer'
  $c.StatusDot.Fill=[System.Windows.Media.BrushConverter]::new().ConvertFromString('#8291A5')
  $c.StartButton.IsEnabled=$true;$c.StopButton.IsEnabled=$false;$script:OptimizeButton.Content='▶  Relancer le diagnostic';$script:OptimizeButton.IsEnabled=$true
  $c.LastUpdate.Text='Surveillance en pause'
})
$c.GamingButton.add_Click({
  $script:GamingMode = -not $script:GamingMode
  if($script:GamingMode){
    $script:Timer.Interval=[TimeSpan]::FromSeconds(1)
    $c.IntervalSelector.IsEnabled=$false
    $c.GamingButton.Content='Désactiver le mode Gaming'
    $c.GatewayPing.Text='Mode Gaming'
    $c.StatusText.Text='Mode Gaming actif'
  }else{
    $script:Timer.Interval=[TimeSpan]::FromSeconds($script:SamplingIntervalSeconds)
    $c.IntervalSelector.IsEnabled=$true
    $c.GamingButton.Content='Activer le mode Gaming'
    $c.StatusText.Text=if($script:Timer.IsEnabled){'Surveillance active'}else{'Prêt à démarrer'}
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
$script:DiagnosticsWorker.add_DoWork({
  param($sender,$e)
  $e.Result = Test-BoostInternetDiagnostics -HostName 'www.cloudflare.com'
})
$script:DiagnosticsWorker.add_RunWorkerCompleted({
  param($sender,$e)
  $c.DiagnosticsButton.IsEnabled = $true
  if ($e.Error) { $c.DiagnosticsResult.Text = 'Diagnostic impossible : ' + $e.Error.Exception.Message; return }
  $r = $e.Result
  $dnsText = if($r.DnsStatus -eq 'Success'){"DNS OK · $($r.DnsMilliseconds) ms"}else{"DNS en échec · $($r.DnsError)"}
  $httpText = if($r.HttpStatus -eq 'Success'){"HTTPS OK · $($r.HttpMilliseconds) ms · HTTP $($r.HttpStatusCode)"}else{"HTTPS en échec · $($r.HttpError)"}
  $c.DiagnosticsResult.Text = $dnsText + [Environment]::NewLine + $httpText
})
$c.DiagnosticsButton.add_Click({
  if(-not $script:DiagnosticsWorker.IsBusy) {
    $c.DiagnosticsButton.IsEnabled = $false
    $c.DiagnosticsResult.Text = 'Vérification DNS et HTTPS en cours...'
    $script:DiagnosticsWorker.RunWorkerAsync()
  }
})
# Lance les outils existants dans une console visible afin de conserver leurs rapports et leur sortie.
function Start-ToolWindow {
  param([string]$Script, [string]$Extra = '', [switch]$Admin)
  $path = Join-Path $PSScriptRoot $Script
  if (-not (Test-Path -LiteralPath $path)) {
    [System.Windows.MessageBox]::Show("Fichier introuvable : $Script",'Boost Internet') | Out-Null
    return
  }
  $arg = '/c powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $path + '" ' + $Extra + ' & echo. & pause'
  try {
    if ($Admin) { Start-Process -FilePath 'cmd.exe' -ArgumentList $arg -WorkingDirectory $PSScriptRoot -Verb RunAs }
    else { Start-Process -FilePath 'cmd.exe' -ArgumentList $arg -WorkingDirectory $PSScriptRoot }
  } catch {
    [System.Windows.MessageBox]::Show('Lancement annulé ou impossible.','Boost Internet') | Out-Null
  }
}
$c.BoostButton.add_Click({
  $msg = 'Le boost lance une mesure avant/après puis applique les réglages proposés par Boost-Connexion.ps1. Les changements sont réversibles avec « Annuler les réglages ». Une confirmation Windows administrateur sera demandée. Continuer ?'
  if ([System.Windows.MessageBox]::Show($msg,'Booster ma connexion','YesNo','Question') -eq 'Yes') {
    Start-ToolWindow -Script 'Boost-Connexion.ps1' -Admin
  }
})
$c.RevertButton.add_Click({
  $msg = 'Restaurer les réglages réseau sauvegardés par Boost Internet ?'
  if ([System.Windows.MessageBox]::Show($msg,'Annuler les réglages','YesNo','Question') -eq 'Yes') {
    Start-ToolWindow -Script 'Boost-Connexion.ps1' -Extra '-Revert' -Admin
  }
})
$c.DiagButton.add_Click({ Start-ToolWindow -Script 'Diagnostic-Reseau.ps1' })
$c.FollowButton.add_Click({ Start-ToolWindow -Script 'Suivi-Connexion.ps1' })
$c.ReportButton.add_Click({
  $desktop = [Environment]::GetFolderPath('Desktop')
  $latest = @(Get-ChildItem -LiteralPath $desktop -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -like 'Rapport-Boost-Connexion-*.html' -or $_.Name -like 'Diagnostic-Reseau-*.txt' }) |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($latest) {
    Start-Process -FilePath $latest.FullName
  } else {
    [System.Windows.MessageBox]::Show('Aucun rapport trouvé sur le Bureau. Lance d''abord un boost ou un diagnostic.','Boost Internet') | Out-Null
  }
})

$c.HtmlReportButton.add_Click({
  if($script:Samples.Count -eq 0) {
    [System.Windows.MessageBox]::Show('Lance d''abord la surveillance pour collecter des mesures.','Boost Internet') | Out-Null
    return
  }
  $desktop = [Environment]::GetFolderPath('Desktop')
  $path = Join-Path $desktop ('BoostInternet-rapport-{0}.html' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
  try {
    $scoreValue = $null
    if($script:ScoreValue.Text -match '^(\d+)\s*/\s*100$') { $scoreValue = [int]$Matches[1] }
    $file = Export-BoostInternetHtmlReport -Samples @($script:Samples) -Path $path -Score $scoreValue
    [System.Windows.MessageBox]::Show(('Rapport créé : '+$file.FullName),'Boost Internet') | Out-Null
  } catch {
    [System.Windows.MessageBox]::Show(('Impossible de créer le rapport : '+$_.Exception.Message),'Boost Internet') | Out-Null
  }
})

$c.RefreshNetworkButton.add_Click({
  try {
    $network = Get-NetworkSummary
    $gatewayAddress = Get-DefaultGateway
    $c.AdapterName.Text = $network.Name
    $c.LinkSpeed.Text = $network.Link
    $c.IpAddress.Text = $network.IPv4
    $c.DnsServers.Text = $network.Dns
    $c.GatewaySub.Text = if($gatewayAddress){"Passerelle : $gatewayAddress"}else{'Passerelle non détectée'}
    $c.NetworkRefreshStatus.Text = 'Informations de la carte réseau actualisées.'
  } catch {
    $c.NetworkRefreshStatus.Text = 'Actualisation impossible : ' + $_.Exception.Message
  }
})
$c.CopySummaryButton.add_Click({
  $summary = @(
    'BOOST INTERNET - RÉSUMÉ RÉSEAU'
    ('Date : ' + (Get-Date -Format 'dd/MM/yyyy HH:mm:ss'))
    ('Cible : ' + $script:PingTarget)
    ('Carte : ' + $c.AdapterName.Text)
    ('Score : ' + $script:ScoreValue.Text)
    ('Ping moyen : ' + $c.AvgPing.Text)
    ('Jitter : ' + $c.JitterValue.Text)
    ('Pertes : ' + $c.LossValue.Text + ' %')
    ('Mesures : ' + $script:Sent)
    'Résultats indicatifs ; ICMP peut être filtré.'
  ) -join [Environment]::NewLine
  try {
    [System.Windows.Clipboard]::SetText($summary)
    $c.LastUpdate.Text = 'Résumé réseau copié dans le presse-papiers.'
  } catch {
    $c.LastUpdate.Text = 'Impossible de copier le résumé : ' + $_.Exception.Message
  }
})
$c.ClearHistoryButton.add_Click({
  if($script:Timer.IsEnabled -or $script:Worker.IsBusy) {
    [System.Windows.MessageBox]::Show('Arrête la surveillance et attends la fin de la mesure en cours avant d''effacer les données.','Boost Internet') | Out-Null
    return
  }
  $script:Samples.Clear()
  $script:Sent = 0
  $script:Lost = 0
  Update-HomeMetrics
  $script:ScoreValue.Text = '— / 100'
  $script:ScoreBar.Value = 0
  $script:ScoreDescription.Text = 'Historique effacé — relance une mesure pour recalculer le score.'
  $script:ScoreBreakdown.Text = 'Latence : — / 40 · Jitter : — / 30 · Pertes : — / 30'
  $script:ScoreAdvice.Text = 'Les conseils apparaîtront après les premières mesures.'
  $c.InternetPing.Text = '—'
  $c.GatewayPing.Text = '—'
  $c.LossValue.Text = '—'
  $c.LossSub.Text = 'Aucune mesure'
  $c.MinPing.Text = '—'; $c.AvgPing.Text = '—'; $c.MaxPing.Text = '—'; $c.JitterValue.Text = '—'
  $c.ChartScale.Text = 'En attente'
  $c.LastUpdate.Text = 'Mesures de la session effacées.'
  Draw-PingChart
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
$c.SpeedChart.add_SizeChanged({Draw-SpeedChart})
$window.add_Closed({$script:Timer.Stop();$script:LiveSpeedUiTimer.Stop();if($script:LiveSpeedState){$script:LiveSpeedState.Cancel=$true}})
[void]$window.ShowDialog()
