# Wiki.js for TOS 7 App Center

Packaging repository: **tos-wikijs** — https://github.com/v3nel/tos-wikijs

This tree builds two TerraMaster TOS 7 App Center Docker packages for [Wiki.js](https://github.com/requarks/wiki), a modern wiki engine with a visual editor, Markdown, search and page history. One archive per architecture, from the same sources: `x86_64` (AMD64) and `aarch64` (ARM64).

The packaging in this repository (Compose templates, language file, icon, build scripts and this README) is Copyright (c) 2026 Venel, under the MIT License in `LICENSE`. Wiki.js itself remains Copyright (c) Nicolas Giard and contributors, AGPL-3.0. This repository does not vendor the application. See `NOTICE`.

`publisher` in `config.ini` and `auth` in all 26 language sections are `Venel`. `help` stays the upstream issue tracker, https://github.com/requarks/wiki/issues. `official` stays https://js.wiki. No `TZ` value is set: the NAS decides the timezone (guide chapter 9, rule 7).

Pinned image, Docker Hub only: `requarks/wiki:2.5.317`. This is the 2.x line (tag `2.5.317`, the same image as the floating tag `2`); Wiki.js 3.x is a different major version and is not used.

| TOS architecture | OCI manifest |
|---|---|
| `x86_64` (linux/amd64) | `sha256:1c7b37a0171577903883c50ffc8fcff98f6de323c80fb629061a4e06562dcf1d` |
| `aarch64` (linux/arm64) | `sha256:38425eed7165f4af8c0dd60b8b99cef74fd31292c455d35cff282fa244376d81` |

Host port `13000`. Data (pages, uploads and the SQLite database `db.sqlite`) is in `./data`. The database is SQLite, selected with `DB_TYPE=sqlite` and `DB_FILEPATH`, so no database container and no password are needed. The container runs as `1000:1000` (the image's `node` user), with `cap_drop: ALL` and `no-new-privileges`.

Build both archives and run the official self-test: `make`. Official self-test on 9 December 2026 (`TOSAppSelfTestingTool` 1.0.3), both archives and both source directories: **check passed, 1 warning** (`D16`: relative `./data` bind mount, a supported form per guide 9.3).

| Archive | SHA-256 |
|---|---|
| `dist/wikijs_x86_64.tar.gz` | `09a66e743fd8ae010d7fd6f946098c061980d858b8f8a663cab403f8363e639f` |
| `dist/wikijs_aarch64.tar.gz` | `7f63ff93d6e70ca7a080834761f41282defe3f529e12f4cfecb9d3fa8e28b734` |

The same sums are in `SHA256SUMS`. The build is reproducible. Not verified on a real TOS NAS: see the test table below.

---

# Paquet TOS 7 App Center pour Wiki.js

Paquet Docker pour le centre d'applications TerraMaster TOS 7 : [Wiki.js](https://github.com/requarks/wiki) (AGPL-3.0), moteur de wiki moderne avec éditeur visuel, Markdown, recherche et historique des pages. Deux archives, `x86_64` (AMD64) et `aarch64` (ARM64), à partir des mêmes sources.

Guide suivi : [terramaster-tos/tos-app-pkg-tools](https://github.com/terramaster-tos/tos-app-pkg-tools) **v2.7**, chapitres 8, 9, 15 et 16. Outil officiel : `TOSAppSelfTestingTool` **v1.0.3-beta**.

## Ce qui a été construit

Chaque archive contient exactement les quatre fichiers du chapitre 9.2 : `config.ini`, `wikijs.lang` (26 langues), `wikijs.svg` (icône originale, pas le logo amont) et `docker-compose.yml` (Compose 3.8, image épinglée par empreinte, utilisateur `1000:1000`, contrôle de santé).

| Chemin | Contenu |
|---|---|
| `package/templates/` | Modèles `config.ini` et `docker-compose.yml` |
| `package/common/` | Fichier de langue et icône |
| `package/x86_64/`, `package/aarch64/` | Arbres rendus |
| `image-lock.json` | Version et empreintes SHA-256 |
| `scripts/build.sh`, `Makefile` | Construction et contrôle |
| `dist/` | Archives, sommes SHA-256, rapports de l'outil officiel |
| `LICENSE` / `NOTICE` | MIT pour le packaging (Venel) ; Wiki.js reste AGPL-3.0 |

L'identifiant est `wikijs`. Catégories : `Utilities`, `Web_Services`. Interface web sur le port `13000` : `path` = `http://${ip}:13000`, `open_path` = `true`, `x-app-meta` présent.

## Version épinglée

Image `requarks/wiki:2.5.317` (Docker Hub), index `sha256:e4708eed80c014449c0c8426c8d466c7a52a62131555bb44372fa48378b448b8`, résolue le 9 décembre 2026. Chaque paquet épingle le manifeste de son architecture (tableau ci-dessus), pas l'index. L'étiquette `latest` n'est pas utilisée. L'étiquette `2.5.317` est la ligne 2.x, identique à l'étiquette flottante `2`. Wiki.js 3.x est une autre version majeure (autre modèle de base de données) et n'est pas utilisée. L'image fixe déjà l'utilisateur `node` (UID 1000) ; le Compose le répète. SQLite est choisi par `DB_TYPE=sqlite` et `DB_FILEPATH=/wiki/data/db.sqlite`.

## Construire

```bash
make
```

Le script télécharge `TOSAppSelfTestingTool_amd64` v1.0.3-beta (SHA-256 vérifié), régénère les arbres, produit des archives reproductibles et relance l'outil officiel.

## Installation et utilisation

1. Installer et activer **DockerEngine**, puis installer l'archive qui correspond au processeur (`uname -m` : `x86_64` ou `aarch64`).
2. Ouvrir `http://<ip-du-nas>:13000` (nouvel onglet).
3. Au premier accès, l'assistant « Wiki.js Setup » demande l'adresse du site et crée le compte administrateur. Rien n'est à préparer avant.
4. Sauvegarder `./data` (pages, fichiers envoyés, `db.sqlite`).

Une application Docker n'est pas mise à jour par la plateforme (chapitre 9.6.2) : nouvelle version = désinstallation puis réinstallation. Les données sont conservées sauf si l'utilisateur coche la suppression.

## Données et droits

| Élément | Valeur |
|---|---|
| Utilisateur du conteneur | `1000:1000` |
| Capacités | `cap_drop: ALL`, `no-new-privileges` |
| Données | `./data` vers `/wiki/data` : `db.sqlite` et fichiers |
| Réseau | port hôte `13000` vers le port conteneur `3000`, HTTP |
| Limites | 1 CPU, 512 Mo |
| Contrôle de santé | requête HTTP sur `/healthz` (via `node`) |
| Absents | `privileged`, `network_mode: host`, `docker.sock`, `cap_add`, fuseau `TZ` |

Wiki.js propose en option de la synchronisation Git, des moteurs de recherche externes, etc. : ces fonctions sortent du cadre du paquet et n'ont pas été essayées.

## Ce qui a été testé

| Test | Résultat |
|---|---|
| `TOSAppSelfTestingTool -c` sur les deux archives et les deux dossiers | **check passed**, 1 avertissement (`D16`, `./data`) |
| `docker compose config` sur le Compose rendu | Valide (Compose v5.7.1 ; clé `version` signalée obsolète, conservée car le chapitre 9 exige un Compose 3.8) |
| `x86_64`, Compose rendu, hôte Linux x86_64 | Conteneur `healthy`, UID 1000, `/healthz` renvoie 200, la page d'accueil affiche « Wiki.js Setup », `db.sqlite` créée en 1000:1000 |
| `aarch64` (**émulation QEMU**) | Conteneur `healthy`, UID 1000, `/healthz` renvoie 200 |
| Installation réelle sur un NAS TOS 7 | **Non faite** : aucun NAS ni VM TOS disponible |

Avertissement `D16` de l'outil officiel : montage(s) relatif(s) `./data`, forme que le guide (chapitre 9.3) cite comme prise en charge. Les tests simulent le `chown` que la plateforme fait sur les dossiers montés ; le comportement réel de TOS n'a pas été vérifié.

## Liste de contrôle avant soumission (chapitre 16)

| Contrôle | État |
|---|---|
| `config.ini` JSON valide, champs exigés présents, `low_version` = `7.0` | Fait |
| `open_path: true`, `path` en `http://${ip}:13000`, `x-app-meta` présent | Fait |
| `depend` contient `DockerEngine` ; `relation` contient `docker` et `DockerEngine` | Fait |
| 26 langues, `name`/`auth`/`descript` non vides, UTF-8 sans BOM, LF | Fait |
| Icône SVG nommée comme l'identifiant, moins de 50 balises | Fait |
| Image Docker Hub épinglée par empreinte, pas de `latest`, pas de `ghcr.io` | Fait |
| Pas de root, `privileged`, réseau host ni `docker.sock` ; aucun secret dans le Compose | Fait |
| Aucun port système réservé | Fait |
| Dépôt public avec une Release contenant les deux archives | À faire par le propriétaire |
| Identifiant `wikijs` libre sur le portail développeur | À vérifier par le propriétaire |
| Essai sur un vrai TOS 7 (x86_64 et aarch64) | À faire |
