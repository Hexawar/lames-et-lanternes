"""Modération du relais en ligne de Lames & Lanternes (chat du menu, bannissements).

La clé d'administration est le secret ADMIN_KEY du Worker (voir serveur/relais et le README).
Elle n'est jamais dans le dépôt : l'outil la lit dans la variable d'environnement
LAMES_RELAIS_CLE, sinon dans le fichier ~/.lames-relais-cle (une seule ligne).

  python tools/relais_admin.py liste                      messages gardés, bannissements, parties
  python tools/relais_admin.py supprimer 12 [13 ...]       retire ces messages (aussi des écrans)
  python tools/relais_admin.py vider                       efface tout l'historique du chat
  python tools/relais_admin.py bannir --nom Pierre [--minutes 1440] [--effacer]
  python tools/relais_admin.py bannir --source 3fa2c9d01b [--minutes 1440] [--effacer]
  python tools/relais_admin.py lever --nom Pierre | --source 3fa2c9d01b

Un nom banni ne peut plus écrire dans le chat ; une source bannie (pseudonyme de l'adresse de
l'auteur, colonne « source » de la liste) est déconnectée et ne peut plus se connecter du tout
(chat, liste des parties, parties en ligne). --effacer retire aussi ses messages. Durée par
défaut : 24 h. --url vise un autre relais (par exemple http://127.0.0.1:8787 avec wrangler dev).
"""

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

URL = "https://lames-relais.lames-relais.workers.dev"
CLE_FICHIER = Path.home() / ".lames-relais-cle"


def cle() -> str:
    k = os.environ.get("LAMES_RELAIS_CLE", "").strip()
    if not k and CLE_FICHIER.exists():
        k = CLE_FICHIER.read_text(encoding="utf-8").strip()
    if not k:
        sys.exit("Clé d'administration introuvable : variable LAMES_RELAIS_CLE ou fichier %s." % CLE_FICHIER)
    return k


def appel(url: str, corps: dict) -> dict:
    req = urllib.request.Request(
        url.rstrip("/") + "/admin",
        data=json.dumps(corps).encode("utf-8"),
        headers={"Authorization": "Bearer " + cle(), "Content-Type": "application/json",
                 "User-Agent": "LamesEtLanternes-admin"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            texte = r.read().decode("utf-8", "replace")
        try:
            return json.loads(texte)
        except ValueError:
            sys.exit("Réponse inattendue du relais : il n'a sans doute pas encore la modération (à redéployer).")
    except urllib.error.HTTPError as e:
        texte = e.read().decode("utf-8", "replace").strip()
        if e.code == 403:
            sys.exit("Clé refusée par le relais.")
        if e.code == 404 and not texte.startswith("{"):
            sys.exit("Ce relais n'a pas de clé d'administration (secret ADMIN_KEY absent).")
        sys.exit("Erreur %d : %s" % (e.code, texte))
    except urllib.error.URLError as e:
        sys.exit("Relais injoignable : %s" % e.reason)


def heure(ms) -> str:
    return datetime.fromtimestamp(float(ms) / 1000).strftime("%d/%m %H:%M")


def afficher_liste(r: dict) -> None:
    chat = r.get("chat", [])
    print("Chat du menu : %d message(s) gardé(s)" % len(chat))
    if chat:
        print("  %5s  %-11s  %-10s  %-20s  %s" % ("n°", "heure", "source", "nom", "message"))
    for l in chat:
        print("  %5s  %-11s  %-10s  %-20s  %s" % (l.get("id", "?"), heure(l.get("heure", 0)), l.get("src", "?"), l.get("nom", ""), l.get("texte", "")))
    bans = r.get("bans", {})
    lignes = [("nom", k, v) for k, v in bans.get("noms", {}).items()] + [("source", k, v) for k, v in bans.get("sources", {}).items()]
    print("Bannissements : %d" % len(lignes))
    for genre, qui, fin in lignes:
        print("  %-6s %-20s jusqu'au %s" % (genre, qui, heure(fin)))
    parties = r.get("parties", [])
    print("Parties ouvertes : %d · connexions : %d" % (len(parties), r.get("connexions", 0)))
    for p in parties:
        print("  %s  partie de %s, %d/%d joueurs, %s, version %s" % (p.get("code"), p.get("nom"), p.get("joueurs", 0), p.get("max", 4), "en expédition" if p.get("enCours") else "au salon", p.get("version")))


def main() -> None:
    for flux in (sys.stdout, sys.stderr):
        if hasattr(flux, "reconfigure"):
            flux.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description="Modération du relais en ligne de Lames & Lanternes.")
    ap.add_argument("--url", default=URL, help="adresse du relais (défaut : %(default)s)")
    sub = ap.add_subparsers(dest="action", required=True)
    sub.add_parser("liste", help="messages gardés, bannissements, parties ouvertes")
    sp = sub.add_parser("supprimer", help="retirer des messages")
    sp.add_argument("ids", type=int, nargs="+")
    sub.add_parser("vider", help="effacer tout l'historique du chat")
    for nom in ("bannir", "lever"):
        p = sub.add_parser(nom, help="bannir un nom ou une source" if nom == "bannir" else "lever un bannissement")
        g = p.add_mutually_exclusive_group(required=True)
        g.add_argument("--nom")
        g.add_argument("--source")
        if nom == "bannir":
            p.add_argument("--minutes", type=int, default=24 * 60)
            p.add_argument("--effacer", action="store_true", help="retirer aussi ses messages")
    a = ap.parse_args()

    if a.action == "liste":
        afficher_liste(appel(a.url, {"action": "liste"}))
    elif a.action == "supprimer":
        for i in a.ids:
            appel(a.url, {"action": "supprimer", "id": i})
            print("Message %d supprimé." % i)
    elif a.action == "vider":
        r = appel(a.url, {"action": "vider"})
        print("Historique vidé (%d message(s))." % len(r.get("supprimes", [])))
    elif a.action == "bannir":
        r = appel(a.url, {"action": "bannir", "nom": a.nom, "source": a.source, "minutes": a.minutes, "effacer": a.effacer})
        print("Banni jusqu'au %s%s." % (heure(r["jusqua"]), " ; %d message(s) retiré(s)" % len(r["supprimes"]) if a.effacer else ""))
    elif a.action == "lever":
        appel(a.url, {"action": "lever", "nom": a.nom, "source": a.source})
        print("Bannissement levé.")


if __name__ == "__main__":
    main()
