"""Traductions du jeu : le français est la langue source, les autres langues sont des fichiers .po.

Chaque texte français du code (chaîne entre guillemets dans scripts/**/*.gd) sert d'identifiant
(msgid) ; locale/en.po donne sa traduction anglaise (msgstr). Godot traduit tout seul les textes
fixes des Label, Button et infobulles ; les textes composés passent par tr() (voir le README).

    python tools/traductions.py extraire     # ajoute à locale/en.po les nouveaux textes (msgstr vide)
    python tools/traductions.py verifier     # échoue s'il reste des textes sans traduction, ou si une
                                             # traduction est elle-même un texte français traduit autrement
    python tools/traductions.py manquants    # liste les textes sans traduction (fichier:ligne)

Une chaîne qui n'est pas un texte affiché (identifiant, chemin, couleur...) est ignorée d'office
quand elle n'a ni espace, ni majuscule, ni accent ; sinon, la mettre dans IGNORES ci-dessous.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PO = ROOT / "locale" / "en.po"
SOURCES = ["scripts"]

# Chaînes du code qui ne sont pas des textes à traduire (thème, polices, bus audio, HTTP).
IGNORES = {"Segoe UI", "Noto Sans", "DejaVu Sans", "Arial", "RichTextLabel", "Button", "TooltipPanel",
           "TooltipLabel", "CheckBox", "Master", "Windows", "User-Agent: LamesEtLanternes-maj",
           "Accept: application/vnd.github+json", "[img=18x18]res://assets/decor/escalier.png[/img]",
           "enCours", "%02d/%02d/%d %02dh%02d"}
# Mots isolés en minuscules qui sont des textes affichés (pris sinon pour des identifiants).
TEXTES = {"rompu", "avantage", "marque", "mort", "aucun", "vide"}

def _unescape(s: str) -> str:
    return s.replace('\\"', '"').replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


def is_text(s: str) -> bool:
    if s in TEXTES:
        return True
    if s in IGNORES or not re.search(r"[A-Za-zÀ-ÿ]", s):
        return False
    if s.startswith(("res://", "user://", "/root/", "#", "ui_", "http", "ws://", "wss://")):
        return False
    # Balise BBCode ou format seuls ("[color=%s]%s[/color]").
    if re.fullmatch(r"(\[[^\]]*\]|%[-+0-9.]*[sdf%]|[\s:,.()+\-—/|·•])*", s):
        return False
    # Mot entouré de BBCode : "[color=#8ef08e]disponible[/color]".
    if re.search(r"\][a-zà-ÿ]{2,}", s):
        return True
    if " " in s or re.search(r"[À-ÿ]", s) or re.search(r"[A-Z]", s):
        return True
    return False


def _strings_of_file(src: str):
    """(texte, n° de ligne) de chaque chaîne d'un fichier GDScript, commentaires exclus ;
    les chaînes entre triples guillemets comprises."""
    out = []
    i, n, line = 0, len(src), 1
    while i < n:
        ch = src[i]
        if ch == "\n":
            line += 1
        elif ch == "#":
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        elif ch in "\"'":
            if src.startswith(ch * 3, i):
                j = src.index(ch * 3, i + 3)
                out.append((src[i + 3:j], line))
                line += src.count("\n", i, j)
                i = j + 3
                continue
            j = i + 1
            while src[j] != ch:
                j += 2 if src[j] == "\\" else 1
            if ch == '"':
                out.append((src[i + 1:j], line))
            line += src.count("\n", i, j)
            i = j + 1
            continue
        i += 1
    return out


def collect():
    """msgid -> liste des emplacements fichier:ligne."""
    found = {}
    for src in SOURCES:
        for p in sorted((ROOT / src).rglob("*.gd")):
            rel = p.relative_to(ROOT).as_posix()
            text = p.read_text(encoding="utf-8")
            for raw, no in _strings_of_file(text):
                s = _unescape(raw)
                if is_text(s):
                    found.setdefault(s, []).append("%s:%d" % (rel, no))
    return found


# ------------------------------------------------------------------ format .po

def _po_quote(s: str) -> str:
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("\t", "\\t")
    parts = s.split("\n")
    if len(parts) == 1:
        return '"%s"' % parts[0]
    lines = ['""'] + ['"%s\\n"' % p for p in parts[:-1]]
    if parts[-1]:
        lines.append('"%s"' % parts[-1])
    return "\n".join(lines)


def _po_unquote(chunks):
    s = "".join(c[1:-1] for c in chunks)
    out = []
    i = 0
    while i < len(s):
        if s[i] == "\\" and i + 1 < len(s):
            out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\"}.get(s[i + 1], s[i + 1]))
            i += 2
        else:
            out.append(s[i])
            i += 1
    return "".join(out)


HEADER = {"": "Project-Id-Version: Lames et Lanternes\nLanguage: en\nMIME-Version: 1.0\n"
          "Content-Type: text/plain; charset=UTF-8\nContent-Transfer-Encoding: 8bit\n"}


def read_po(path: Path):
    """Entrées dans l'ordre du fichier : msgid -> msgstr."""
    entries = {}
    if not path.exists():
        return dict(HEADER)
    cur = None
    mid, mstr = [], []
    for line in path.read_text(encoding="utf-8").splitlines() + [""]:
        line = line.strip()
        if line.startswith("msgid "):
            if cur == "str":
                entries[_po_unquote(mid)] = _po_unquote(mstr)
            mid, mstr, cur = [line[6:]], [], "id"
        elif line.startswith("msgstr "):
            mstr, cur = [line[7:]], "str"
        elif line.startswith('"'):
            (mid if cur == "id" else mstr).append(line)
        elif cur == "str":
            entries[_po_unquote(mid)] = _po_unquote(mstr)
            cur = None
    return entries


def write_po(path: Path, entries, where):
    path.parent.mkdir(parents=True, exist_ok=True)
    out = []
    for k, v in entries.items():
        if k:
            for w in where.get(k, [])[:3]:
                out.append("#: " + w)
        out.append("msgid " + _po_quote(k))
        out.append("msgstr " + _po_quote(v))
        out.append("")
    path.write_text("\n".join(out), encoding="utf-8", newline="\n")


def main(argv):
    cmd = argv[1] if len(argv) > 1 else "verifier"
    found = collect()
    entries = read_po(PO)
    if cmd == "extraire":
        # Textes disparus du code : retirés du fichier.
        entries = {k: v for k, v in entries.items() if k == "" or k in found}
        added = 0
        for k in found:
            if k not in entries:
                entries[k] = ""
                added += 1
        write_po(PO, entries, found)
        print("%d textes, %d nouveaux" % (len(found), added))
        return 0
    missing = [k for k in found if not entries.get(k)]
    if cmd == "manquants":
        for k in missing:
            print("%s\t%s" % (found[k][0], k.replace("\n", "\\n")))
    # Les traductions doivent garder les mêmes formats (%s, %d...) que le texte français.
    bad = []
    for k, v in entries.items():
        if k and v and sorted(re.findall(r"%[-+0-9.]*[sdf]", k)) != sorted(re.findall(r"%[-+0-9.]*[sdf]", v)):
            bad.append(k)
    for k in bad:
        print("FORMAT DIFFÉRENT : %r" % k)
    # Une traduction qui est elle-même un texte français traduit autrement serait retraduite par
    # erreur (Lang.f traduit ses arguments, Godot les textes des Label) : « Rôdeur » -> « Ranger »,
    # puis « Ranger » (le verbe) -> « Stow ». Changer alors le texte français de l'un des deux.
    clash = [k for k, v in entries.items() if k and v and v != k and entries.get(v) not in (None, "", v)]
    for k in clash:
        print("TRADUCTION RETRADUITE : %r -> %r -> %r" % (k, entries[k], entries[entries[k]]))
    print("%d textes, %d sans traduction, %d formats différents, %d retraduites" % (len(found), len(missing), len(bad), len(clash)))
    return 1 if (missing or bad or clash) and cmd == "verifier" else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
