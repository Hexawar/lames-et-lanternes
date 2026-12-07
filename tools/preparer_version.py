"""Prépare la publication d'une version de Lames & Lanternes (utilisé par le workflow « Publier »).

Sous-commandes :
  version                 affiche la version du projet (application/config/version), après contrôle du format
  presets                 recopie cette version dans export_presets.cfg (version de fichier et de produit Windows)
  notes                   vérifie que data/versions.md et data/versions.en.md (notes en anglais, affichées
                          dans le jeu en anglais) contiennent la section de cette version
  paquet EXE DOSSIER      construit DOSSIER/LamesEtLanternes-<version>-windows.zip (exécutable, README anglais, LISEZMOI, licence)
                          et DOSSIER/notes.md (texte de la release, en anglais puis en français), puis affiche le nom du zip et son SHA-256

Les sorties « cle=valeur » sont ajoutées à $GITHUB_OUTPUT quand la variable existe.
Sans dépendance : bibliothèque standard de Python 3 seulement.
"""
import hashlib
import os
import re
import sys
import zipfile

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FORMAT = re.compile(r"^\d{4}\.\d{2}\.\d{2}\.\d+$")


def lire(chemin):
    with open(os.path.join(RACINE, chemin), encoding="utf-8-sig") as f:
        return f.read().replace("\r\n", "\n")


def sortie(**valeurs):
    for cle, val in valeurs.items():
        print(f"{cle}={val}")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as f:
            for cle, val in valeurs.items():
                f.write(f"{cle}={val}\n")


def erreur(msg):
    print(f"::error::{msg}")
    sys.exit(1)


def version():
    m = re.search(r'^config/version="([^"]*)"', lire("project.godot"), re.M)
    if not m:
        erreur("application/config/version absent de project.godot")
    v = m.group(1)
    if not FORMAT.match(v):
        erreur(f"version « {v} » hors du format AAAA.MM.JJ.x")
    return v


def version_windows(v):
    # Les versions de fichier Windows sont des nombres : 2026.12.03.2 -> 2026.12.3.2
    return ".".join(str(int(p)) for p in v.split("."))


def section_notes(v, chemin="data/versions.md"):
    texte = lire(chemin)
    m = re.search(rf"^## {re.escape(v)}[ \t]*\n(.*?)(?=^## |\Z)", texte, re.M | re.S)
    if not m or not m.group(1).strip():
        erreur(f"{chemin} n'a pas de section « ## {v} » : ajoutez les notes de cette version")
    return m.group(1).strip()


def cmd_presets():
    v = version()
    chemin = os.path.join(RACINE, "export_presets.cfg")
    with open(chemin, encoding="utf-8") as f:
        texte = f.read()
    w = version_windows(v)
    for cle in ("application/file_version", "application/product_version"):
        texte, n = re.subn(rf'^{re.escape(cle)}="[^"]*"', f'{cle}="{w}"', texte, flags=re.M)
        if n != 1:
            erreur(f"{cle} introuvable dans export_presets.cfg")
    with open(chemin, "w", encoding="utf-8", newline="") as f:
        f.write(texte)
    sortie(version_windows=w)


def cmd_paquet(exe, dossier):
    v = version()
    if not os.path.isfile(exe) or os.path.getsize(exe) < 1_000_000:
        erreur(f"exécutable exporté absent ou trop petit : {exe}")
    os.makedirs(dossier, exist_ok=True)
    nom = f"LamesEtLanternes-{v}-windows.zip"
    chemin_zip = os.path.join(dossier, nom)
    # Lisez-moi du zip : README.txt en anglais, LISEZMOI.txt en français (fins de ligne Windows).
    textes = {n: lire(f"tools/{n}").replace("{VERSION}", v).replace("\n", "\r\n") for n in ("README.txt", "LISEZMOI.txt")}
    with zipfile.ZipFile(chemin_zip, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(exe, "LamesEtLanternes/LamesEtLanternes.exe")
        for n, texte in textes.items():
            z.writestr(f"LamesEtLanternes/{n}", "﻿" + texte)
        with open(os.path.join(RACINE, "LICENSE"), "rb") as f:
            z.writestr("LamesEtLanternes/LICENSE.txt", f.read())
    h = hashlib.sha256()
    with open(chemin_zip, "rb") as f:
        for bloc in iter(lambda: f.read(1 << 20), b""):
            h.update(bloc)
    empreinte = h.hexdigest()
    # Texte de la release : l'anglais d'abord, puis le français.
    notes = f"""# English

## Install

1. Download `{nom}` below (Windows 10/11, 64-bit).
2. Unzip it into a folder you can write to (not "Program Files"), then run `LamesEtLanternes.exe`. No installation is needed.

If the game is already installed (version 2026.12.03.2 or later), it updates itself the next time it starts. The game can be played in English: Settings → Language.

The game is not signed: on first launch, Windows SmartScreen may show "Windows protected your PC". Click **More info**, then **Run anyway**.

Your heroes and saves are kept from one version to the next.

## What's new

{section_notes(v, "data/versions.en.md")}

---

# Français

## Installer

1. Téléchargez `{nom}` ci-dessous (Windows 10/11, 64 bits).
2. Décompressez-le dans un dossier où vous pouvez écrire (pas « Program Files »), puis lancez `LamesEtLanternes.exe`. Aucune installation n'est nécessaire.

Si le jeu est déjà installé (version 2026.12.03.2 ou plus récente), il se met à jour tout seul au prochain lancement.

Le jeu n'est pas signé : au premier lancement, Windows SmartScreen peut afficher « Windows a protégé votre ordinateur ». Cliquez sur **Informations complémentaires** puis **Exécuter quand même**.

Vos héros et sauvegardes sont conservés d'une version à l'autre.

## Nouveautés

{section_notes(v)}

---

SHA-256: `{empreinte}`
"""
    with open(os.path.join(dossier, "notes.md"), "w", encoding="utf-8", newline="\n") as f:
        f.write(notes)
    sortie(version=v, zip=nom, sha256=empreinte)


def main(args):
    if not args:
        erreur(__doc__)
    cmd = args[0]
    if cmd == "version":
        sortie(version=version())
    elif cmd == "presets":
        cmd_presets()
    elif cmd == "notes":
        v = version()
        section_notes(v)
        section_notes(v, "data/versions.en.md")
        sortie(notes="ok")
    elif cmd == "paquet" and len(args) == 3:
        cmd_paquet(args[1], args[2])
    else:
        erreur(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
