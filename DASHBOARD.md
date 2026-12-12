# Tableau de bord Boost Internet

Lanceur : double-clique sur `DASHBOARD-Boost.bat`. Le lanceur vérifie la présence du script et de son module avant d'ouvrir la fenêtre WPF.

Le tableau de bord utilise Windows PowerShell 5.1 et WPF, intégrés à Windows. Aucun droit administrateur n'est requis pour les fonctions de surveillance.

## Fonctions

- Ping en direct vers une cible personnalisable (par défaut `1.1.1.1`) et vers la passerelle locale.
- Pertes de paquets, latence minimum / moyenne / maximum et jitter (variation moyenne entre deux mesures réussies consécutives).
- Graphique des 60 dernières mesures avec grille, échelle et repère de la dernière mesure.
- Panneau « Optimisation » : booster la connexion, annuler les réglages, diagnostic réseau, suivi de stabilité et ouverture du dernier rapport (les scripts doivent rester dans le même dossier que `Dashboard-Boost.ps1`).
- Interface sombre, cartes de statistiques, panneaux distincts et zone de contenu défilante pour les fenêtres plus petites.
- Carte « Qualité du réseau » avec score indicatif sur 100, calculé à partir de la latence moyenne (50 %), du jitter (30 %) et des pertes de paquets (20 %). Le score reste masqué tant qu'au moins 5 mesures Internet réussies ne sont pas disponibles ; les seuils sont documentés et testés dans le module. Ce score ne représente pas le débit descendant/montant ni une garantie de qualité en jeu.
- Le bouton principal « Optimiser maintenant » rend l'action de boost plus facile à repérer. La surveillance reste en lecture seule et l'optimisation conserve sa confirmation avant élévation.
- Informations locales sur la carte réseau, la vitesse du lien, l'adresse IPv4 et les DNS.
- Mode Gaming : mesures plus fréquentes vers la cible choisie, avec moins de trafic de diagnostic local.
- **Test de débit en direct (10 s)** : 4 connexions en parallèle vers Cloudflare, compteur MB/s en temps réel et courbe. Comme les sites de speedtest, le début du test (montée en puissance TCP, 2 s) est écarté de la moyenne ; le résultat affiche le débit soutenu, le pic et le volume transféré (de quelques centaines de Mo à plus de 1 Go selon ta connexion). Bouton « Arrêter » pour interrompre.
- Graphique du ping : aire dégradée, moyenne en pointillés, pertes marquées en rouge, dernière valeur affichée.
- Test de débit rapide descendant et montant via Cloudflare, lancé uniquement au clic. Le test transfère environ 7 Mo au total (5 Mo reçus et 2 Mo envoyés sous forme de données aléatoires). Le résultat s'affiche en Mbps et en MB/s (1 MB/s = 8 Mbps), comme les tests de débit courants.
- Export CSV de l'historique des mesures sur le Bureau.

## Confidentialité et fonctionnement

- La surveillance est arrêtée tant que l'utilisateur ne clique pas sur « Démarrer la surveillance ».
- Le test de débit ne démarre que si l'utilisateur clique sur son bouton.
- Les pings sont réalisés localement avec ICMP ; le test de débit contacte `speed.cloudflare.com`.
- Aucune télémétrie permanente, aucun compte et aucun réglage Windows ou réseau ne sont modifiés.
- L'historique reste en mémoire pendant la session et n'est écrit sur disque que lorsque l'utilisateur demande l'export CSV.
- Le bouton « Arrêter » interrompt les mesures de ping.
- Certains routeurs, pare-feu ou fournisseurs filtrent ICMP. Un échec de ping ne prouve donc pas à lui seul une panne Internet.
- Le débit mesuré dépend du serveur de test, de la charge réseau et de l'heure. Ce n'est pas une garantie du débit disponible dans les jeux.

## Compatibilité

Windows 10/11 et Windows PowerShell 5.1. Le test de débit nécessite une connexion Internet et l'accès à `speed.cloudflare.com`.

## Packaging EXE

Le script et son module restent fournis en source dans cette PR. La création d'un exécutable autonome et sa validation sur une installation Windows propre sont une étape distincte, avant toute mise en vente.
