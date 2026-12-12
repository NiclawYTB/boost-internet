# Tableau de bord Boost Internet

Lanceur : double-clique sur DASHBOARD-Boost.bat.

Le tableau de bord utilise Windows PowerShell 5.1 et WPF, intégrés à Windows. Il affiche :
- la latence vers 1.1.1.1 et vers la passerelle IPv4 locale ;
- le taux d'échecs des tests Internet ;
- un historique graphique des 60 dernières mesures ;
- les statistiques minimum, moyenne et maximum ;
- la carte réseau active, sa vitesse de lien, l'adresse IPv4 et les DNS.

## Confidentialité et fonctionnement

- La surveillance reste arrêtée tant que l'utilisateur ne clique pas sur « Démarrer la surveillance ».
- Les mesures sont réalisées localement avec des requêtes ICMP.
- Aucune donnée n'est envoyée à un serveur et aucun réglage réseau n'est modifié.
- Le bouton « Arrêter » interrompt les mesures.
- Certains routeurs, pare-feu ou fournisseurs filtrent ICMP. Un échec de ping ne prouve donc pas à lui seul une panne Internet.
- La vitesse affichée est celle du lien de la carte réseau, pas un test de débit Internet.

## Compatibilité

Windows 10/11 et Windows PowerShell 5.1. Aucun droit administrateur requis.

## Préparation de la version EXE

Cette version est le dashboard PowerShell/WPF source. Le packaging en exécutable autonome et la signature du binaire seront traités dans une étape dédiée après validation sur Windows.
