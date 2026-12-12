# Boost Internet

[![PowerShell validation](https://github.com/NiclawYTB/boost-internet/actions/workflows/powershell.yml/badge.svg)](https://github.com/NiclawYTB/boost-internet/actions/workflows/powershell.yml)
[![Windows executable releases](https://github.com/NiclawYTB/boost-internet/actions/workflows/release-exe.yml/badge.svg)](https://github.com/NiclawYTB/boost-internet/actions/workflows/release-exe.yml)

Un script Windows qui **mesure ta connexion avant/après**, applique quelques réglages sûrs et génère un **rapport chiffré**. Un double-clic, environ 2 minutes, annulable en un clic.

> ⚠️ Ça n'augmente **pas** le débit de ton abonnement. Ça réduit les temps d'attente (ouverture des pages, réactivité). Si ta connexion répondait déjà vite, le gain sera faible, et le rapport te le dit franchement.

## Version .exe (tout-en-un)

Télécharge **BoostInternet.exe** depuis la page [Releases](https://github.com/NiclawYTB/boost-internet/releases). Un menu propose : booster la connexion, annuler les réglages, diagnostic réseau, suivi de stabilité et tableau de bord. Les scripts sont embarqués dans l'exe, rien à extraire ni à installer.

L'exe n'est pas signé : Windows SmartScreen ou ton antivirus peuvent afficher un avertissement. Les sources sont dans ce dépôt (`launcher/BoostInternet.cs`) et tu peux le reconstruire toi-même avec `Build-Exe.ps1`. À chaque tag Git `v*`, GitHub Actions compile l'exe sur Windows et publie le binaire ainsi que son empreinte SHA-256 dans une Release. Le binaire compilé n'est pas conservé dans le dépôt.

## Publication d'une version

Pour publier une nouvelle version, crée et pousse un tag versionné (par exemple `v1.2.0`). Le workflow compile l'exécutable sur Windows, vérifie son en-tête PE, calcule son checksum SHA-256 puis joint les deux fichiers à la Release GitHub.

```powershell
git tag v1.2.0
git push origin v1.2.0
```

## Fichiers de développement

| Fichier | Rôle |
|---|---|
| `Build-Exe.ps1` | Compile le lanceur Windows et embarque les scripts requis |
| `launcher/BoostInternet.cs` | Source du lanceur graphique |
| `.github/workflows/release-exe.yml` | Compile et publie l'exécutable à chaque tag `v*` |
| `.github/workflows/powershell.yml` | Vérification de syntaxe et tests PowerShell sur Windows |

Les tests utilisent [Pester](https://pester.dev) 5 :

```powershell
Invoke-Pester -Path .\tests -CI
```

Le reste du README conserve les instructions utilisateur et la description fonctionnelle existantes.
