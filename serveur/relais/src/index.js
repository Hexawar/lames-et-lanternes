// Relais en ligne de « Lames & Lanternes » : liste des parties en attente, chat du menu et
// transport des parties en réseau. Chaque joueur, hôte compris, ouvre un WebSocket vers ce relais :
// aucune connexion entrante chez personne, donc aucun port à ouvrir sur sa box.
//
// Un seul Durable Object (« monde ») tient toutes les connexions. Grâce à l'API d'hibernation, il
// dort entre deux messages (pas de durée facturée) ; l'état de chaque connexion est rangé dans sa
// pièce jointe (serializeAttachment) et les connexions sont retrouvées par étiquettes :
//   ip:<adresse>      toutes, pour limiter le nombre de connexions par adresse ;
//   salle             joueurs du menu (liste des parties, chat) ;
//   hote, h:<code>    hôte de la partie <code> ;
//   g:<code>          hôte et joueurs de la partie <code> ;
//   p:<code>:<id>     joueur <id> de la partie <code>.
//
// Modération : POST /admin avec l'en-tête « Authorization: Bearer <clé> » (secret ADMIN_KEY du
// Worker, jamais dans le jeu ni dans le dépôt ; sans lui, /admin n'existe pas) et un corps JSON
// {"action": ...} : "liste" (messages gardés avec leur numéro et leur source, bannissements,
// parties), "supprimer" {id}, "vider", "bannir" {nom | source, minutes, effacer}, "lever"
// {nom | source}. La source d'un message est un pseudonyme de l'adresse de son auteur (empreinte
// salée) : on peut bannir une adresse sans jamais la voir. Outil : tools/relais_admin.py.
//
// Connexion : /ws?role=salle | role=hote | role=rejoindre&code=<code>&id=<id>, puis premier message
// texte {"t":"bonjour","nom":...,"version":...}. Messages texte (JSON) : voir webSocketMessage.
// Paquets binaires d'une partie : identifiant (int32, petit-boutiste) puis données. L'hôte (id 1)
// donne le destinataire (0 : tous ses joueurs, -n : tous sauf n) ; un joueur écrit toujours à
// l'hôte. Le relais remplace l'identifiant par celui de l'expéditeur : personne ne peut se faire
// passer pour un autre.

import { DurableObject } from "cloudflare:workers";

const MAX_JOUEURS = 4;            // hôte compris
const NOM_MAX = 20;
const CHAT_MAX = 200;
const HISTORIQUE = 30;            // messages du chat du menu gardés pour les arrivants
const CONNEXIONS_PAR_IP = 8;
const CHAT_RAFALE = 3;            // messages permis d'affilée...
const CHAT_RECHARGE_MS = 2000;    // ...puis un de plus toutes les 2 secondes
const PAQUET_MAX = 1 << 20;
const TEXTE_MAX = 4096;
const LETTRES = "ABCDEFGHJKLMNPQRSTUVWXYZ";   // codes de partie sans I ni O (confondus avec 1 et 0)
const BAN_DEFAUT_MIN = 24 * 60;
const BAN_MAX_MIN = 365 * 24 * 60;

// Comparaison de la clé d'administration en temps constant.
function egal(a, b) {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  if (x.byteLength !== y.byteLength) return false;
  return crypto.subtle.timingSafeEqual(x, y);
}

function json(obj, status = 200) {
  return new Response(JSON.stringify(obj, null, 1), {
    status,
    headers: { "content-type": "application/json; charset=utf-8" },
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const monde = () => env.RELAIS.get(env.RELAIS.idFromName("monde"));
    if (url.pathname === "/admin") {
      if (!env.ADMIN_KEY) return new Response("Introuvable.\n", { status: 404 });
      if (request.method !== "POST") return new Response("POST attendu.\n", { status: 405 });
      const cle = (request.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
      if (!egal(cle, env.ADMIN_KEY)) return new Response("Clé refusée.\n", { status: 403 });
      return monde().fetch(request);
    }
    if (url.pathname !== "/ws") {
      return new Response("Lames & Lanternes : relais en ligne.\n", {
        headers: { "content-type": "text/plain; charset=utf-8" },
      });
    }
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("WebSocket attendu.\n", { status: 426 });
    }
    const role = url.searchParams.get("role");
    if (!["salle", "hote", "rejoindre"].includes(role)) {
      return new Response("Rôle inconnu.\n", { status: 400 });
    }
    return monde().fetch(request);
  },
};

// Texte reçu d'un joueur : sans caractère de contrôle, sans crochets (mise en forme du jeu),
// raccourci à max caractères.
function nettoyer(texte, max) {
  return String(texte ?? "")
    .replace(/[\u0000-\u001f\u007f-\u009f]/g, " ")
    .replace(/\[/g, "(")
    .replace(/\]/g, ")")
    .trim()
    .slice(0, max)
    .trim();
}

function ouvert(ws) {
  return ws.readyState === WebSocket.OPEN;
}

// Pièce jointe d'une connexion ouverte, admise et pas encore partie ; null sinon.
function actif(ws) {
  if (!ouvert(ws)) return null;
  const a = ws.deserializeAttachment();
  return a?.admis && !a.parti ? a : null;
}

export class Relais extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    // Le jeu envoie « ping » toutes les 25 s pour garder la connexion : réponse sans réveiller l'objet.
    this.ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
  }

  // Sel des sources, tiré une fois pour toutes.
  async sel() {
    let sel = await this.ctx.storage.get("sel");
    if (!sel) {
      sel = crypto.randomUUID();
      await this.ctx.storage.put("sel", sel);
    }
    return sel;
  }

  // Pseudonyme d'une adresse : 10 caractères d'une empreinte salée (l'adresse n'est pas gardée).
  async source(ip) {
    const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode((await this.sel()) + "|" + ip));
    return [...new Uint8Array(d)].slice(0, 5).map((b) => b.toString(16).padStart(2, "0")).join("");
  }

  // Bannissements en cours : {noms: {nom en minuscules: fin}, sources: {source: fin}} (fin en ms).
  async bans() {
    const b = (await this.ctx.storage.get("bans")) ?? { noms: {}, sources: {} };
    const now = Date.now();
    let change = false;
    for (const k of ["noms", "sources"]) {
      for (const [x, fin] of Object.entries(b[k])) {
        if (fin <= now) {
          delete b[k][x];
          change = true;
        }
      }
    }
    if (change) await this.ctx.storage.put("bans", b);
    return b;
  }

  diffuserSalle(msg) {
    const texte = JSON.stringify(msg);
    for (const s of this.ctx.getWebSockets("salle")) if (actif(s)) s.send(texte);
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === "/admin") return this.admin(request);
    const role = url.searchParams.get("role");
    const ip = request.headers.get("CF-Connecting-IP") || "local";
    const src = await this.source(ip);
    const [client, ws] = Object.values(new WebSocketPair());
    // Refus : la raison est envoyée et la connexion devient inerte ; c'est le jeu qui la ferme
    // après l'avoir lue (une fermeture côté relais peut lui faire perdre le dernier message).
    const refuser = (raison) => {
      this.ctx.acceptWebSocket(ws, ["ip:" + ip]);
      ws.serializeAttachment({ role: "refuse", parti: true });
      ws.send(JSON.stringify({ t: "erreur", raison }));
      return new Response(null, { status: 101, webSocket: client });
    };
    if (this.ctx.getWebSockets("ip:" + ip).filter((s) => ouvert(s) && !s.deserializeAttachment()?.parti).length >= CONNEXIONS_PAR_IP) {
      return refuser("trop");
    }
    const banni = (await this.bans()).sources[src];
    if (banni) {
      this.ctx.acceptWebSocket(ws, ["ip:" + ip]);
      ws.serializeAttachment({ role: "refuse", parti: true });
      ws.send(JSON.stringify({ t: "erreur", raison: "banni", jusqua: banni }));
      return new Response(null, { status: 101, webSocket: client });
    }
    const tags = ["ip:" + ip];
    const piece = { role, admis: false, src };
    if (role === "salle") {
      tags.push("salle");
    } else if (role === "hote") {
      let code;
      do {
        code = Array.from(crypto.getRandomValues(new Uint8Array(5)), (b) => LETTRES[b % LETTRES.length]).join("");
      } while (this.ctx.getWebSockets("h:" + code).length > 0);
      tags.push("hote", "h:" + code, "g:" + code);
      Object.assign(piece, { code, peer: 1, titre: "", enCours: false });
    } else {
      const code = nettoyer(url.searchParams.get("code"), 8).toUpperCase();
      const id = Number(url.searchParams.get("id"));
      const hote = this.hote(code);
      if (!hote) return refuser("introuvable");
      if (this.joueurs(code).length >= MAX_JOUEURS - 1) return refuser("complete");
      if (!Number.isInteger(id) || id < 2 || id > 0x7fffffff || this.ctx.getWebSockets(`p:${code}:${id}`).some(ouvert)) {
        return refuser("identifiant");
      }
      tags.push("g:" + code, `p:${code}:${id}`);
      Object.assign(piece, { code, peer: id });
    }
    this.ctx.acceptWebSocket(ws, tags);
    ws.serializeAttachment(piece);
    return new Response(null, { status: 101, webSocket: client });
  }

  // Hôte de la partie (admis, connexion ouverte), ou null.
  hote(code) {
    return this.ctx.getWebSockets("h:" + code).find(actif) ?? null;
  }

  // Joueurs admis de la partie, hôte non compris.
  joueurs(code) {
    return this.ctx.getWebSockets("g:" + code).filter((s) => actif(s)?.role === "rejoindre");
  }

  parties() {
    const liste = [];
    for (const s of this.ctx.getWebSockets("hote")) {
      const a = actif(s);
      if (!a) continue;
      liste.push({
        code: a.code, nom: a.nom, version: a.version, titre: a.titre, enCours: a.enCours,
        joueurs: 1 + this.joueurs(a.code).length, max: MAX_JOUEURS,
      });
    }
    return liste;
  }

  diffuserParties() {
    const msg = JSON.stringify({ t: "parties", parties: this.parties() });
    for (const s of this.ctx.getWebSockets("salle")) if (actif(s)) s.send(msg);
  }

  async webSocketMessage(ws, message) {
    const a = ws.deserializeAttachment();
    if (!a || a.role === "refuse") return;
    if (typeof message !== "string") return this.paquet(ws, a, message);
    if (message.length > TEXTE_MAX) return;
    let m;
    try {
      m = JSON.parse(message);
    } catch {
      return;
    }
    if (!m || typeof m !== "object") return;
    if (m.t === "bonjour" && !a.admis) return this.bonjour(ws, a, m);
    if (!a.admis) return;
    if (m.t === "chat" && a.role === "salle") return this.chat(ws, a, m);
    if (m.t === "infos" && a.role === "hote") {
      a.titre = nettoyer(m.titre, 60);
      a.enCours = m.enCours === true;
      ws.serializeAttachment(a);
      return this.diffuserParties();
    }
    if (m.t === "exclure" && a.role === "hote") {
      for (const s of this.ctx.getWebSockets(`p:${a.code}:${Number(m.id)}`)) {
        if (!actif(s)) continue;
        s.send(JSON.stringify({ t: "erreur", raison: "exclu" }));
        this.depart(s);
      }
    }
  }

  async bonjour(ws, a, m) {
    a.nom = nettoyer(m.nom, NOM_MAX) || "Aventurier";
    a.version = nettoyer(m.version, 32);
    if (a.role === "salle") {
      a.admis = true;
      a.jetons = CHAT_RAFALE;
      a.maj = Date.now();
      ws.serializeAttachment(a);
      const chat = ((await this.ctx.storage.get("chat")) ?? []).map(({ src, ...l }) => l);
      ws.send(JSON.stringify({ t: "bienvenue", parties: this.parties(), chat }));
      return;
    }
    if (a.role === "hote") {
      a.admis = true;
      ws.serializeAttachment(a);
      ws.send(JSON.stringify({ t: "hote", code: a.code }));
      return this.diffuserParties();
    }
    // Joueur qui rejoint : la partie doit encore exister, avoir de la place et la même version.
    const hote = this.hote(a.code);
    if (!hote) return this.refuserJoueur(ws, { t: "erreur", raison: "introuvable" });
    const h = hote.deserializeAttachment();
    if (h.version !== a.version) return this.refuserJoueur(ws, { t: "erreur", raison: "version", version: h.version });
    if (this.joueurs(a.code).length >= MAX_JOUEURS - 1) return this.refuserJoueur(ws, { t: "erreur", raison: "complete" });
    a.admis = true;
    ws.serializeAttachment(a);
    ws.send(JSON.stringify({ t: "rejoint", id: a.peer, nom: h.nom }));
    hote.send(JSON.stringify({ t: "arrivee", id: a.peer }));
    this.diffuserParties();
  }

  refuserJoueur(ws, msg) {
    ws.serializeAttachment({ role: "refuse", parti: true });
    ws.send(JSON.stringify(msg));
  }

  async chat(ws, a, m) {
    const texte = nettoyer(m.texte, CHAT_MAX);
    if (!texte) return;
    // Anti-rafale : CHAT_RAFALE messages d'affilée, puis un toutes les CHAT_RECHARGE_MS.
    const now = Date.now();
    a.jetons = Math.min(CHAT_RAFALE, a.jetons + (now - a.maj) / CHAT_RECHARGE_MS);
    a.maj = now;
    if (a.jetons < 1) {
      ws.serializeAttachment(a);
      ws.send(JSON.stringify({ t: "lent" }));
      return;
    }
    a.jetons -= 1;
    if (typeof m.nom === "string") a.nom = nettoyer(m.nom, NOM_MAX) || a.nom;
    ws.serializeAttachment(a);
    const b = await this.bans();
    const fin = b.noms[a.nom.toLowerCase()] ?? b.sources[a.src];
    if (fin) {
      ws.send(JSON.stringify({ t: "banni", jusqua: fin }));
      return;
    }
    const id = ((await this.ctx.storage.get("chatSeq")) ?? 0) + 1;
    await this.ctx.storage.put("chatSeq", id);
    const ligne = { id, nom: a.nom, texte, heure: now };
    const chat = (await this.ctx.storage.get("chat")) ?? [];
    chat.push({ ...ligne, src: a.src });
    await this.ctx.storage.put("chat", chat.slice(-HISTORIQUE));
    this.diffuserSalle({ t: "chat", ...ligne });
  }

  // Modération (clé vérifiée par le Worker avant d'arriver ici).
  async admin(request) {
    let m;
    try {
      m = await request.json();
    } catch {
      return json({ erreur: "corps JSON attendu" }, 400);
    }
    const chat = (await this.ctx.storage.get("chat")) ?? [];
    switch (m?.action) {
      case "liste":
        return json({
          chat,
          bans: await this.bans(),
          parties: this.parties(),
          connexions: this.ctx.getWebSockets().filter((s) => actif(s)).length,
        });
      case "supprimer": {
        const id = Number(m.id);
        const reste = chat.filter((l) => l.id !== id);
        if (reste.length === chat.length) return json({ erreur: "message introuvable" }, 404);
        await this.ctx.storage.put("chat", reste);
        this.diffuserSalle({ t: "supprime", id });
        return json({ ok: true, supprimes: [id] });
      }
      case "vider":
        await this.ctx.storage.put("chat", []);
        this.diffuserSalle({ t: "vide" });
        return json({ ok: true, supprimes: chat.map((l) => l.id) });
      case "bannir": {
        const minutes = Math.min(BAN_MAX_MIN, Math.max(1, Number(m.minutes) || BAN_DEFAUT_MIN));
        const fin = Date.now() + minutes * 60000;
        const b = await this.bans();
        const nom = m.nom ? nettoyer(m.nom, NOM_MAX).toLowerCase() : "";
        const source = m.source ? String(m.source).toLowerCase() : "";
        if (!nom && !source) return json({ erreur: "nom ou source attendu" }, 400);
        if (nom) b.noms[nom] = fin;
        if (source) b.sources[source] = fin;
        await this.ctx.storage.put("bans", b);
        // Une adresse bannie est déconnectée tout de suite (ses parties hébergées sont fermées).
        if (source) {
          for (const s of this.ctx.getWebSockets()) {
            const a = actif(s);
            if (a?.src !== source) continue;
            try { s.send(JSON.stringify({ t: "erreur", raison: "banni", jusqua: fin })); } catch {}
            this.depart(s);
            const c = s.deserializeAttachment();
            c.parti = true;
            try { s.serializeAttachment(c); } catch {}
          }
        }
        let supprimes = [];
        if (m.effacer) {
          const de = (l) => (nom && l.nom.toLowerCase() === nom) || (source && l.src === source);
          supprimes = chat.filter(de).map((l) => l.id);
          await this.ctx.storage.put("chat", chat.filter((l) => !de(l)));
          for (const id of supprimes) this.diffuserSalle({ t: "supprime", id });
        }
        return json({ ok: true, jusqua: fin, supprimes });
      }
      case "lever": {
        const b = await this.bans();
        if (m.nom) delete b.noms[nettoyer(m.nom, NOM_MAX).toLowerCase()];
        if (m.source) delete b.sources[String(m.source).toLowerCase()];
        await this.ctx.storage.put("bans", b);
        return json({ ok: true, bans: b });
      }
    }
    return json({ erreur: "action inconnue" }, 400);
  }

  paquet(ws, a, donnees) {
    if (!a.admis || a.role === "salle" || donnees.byteLength < 4 || donnees.byteLength > PAQUET_MAX) return;
    const vers = new DataView(donnees).getInt32(0, true);
    const sortie = new Uint8Array(donnees.slice(0));
    new DataView(sortie.buffer).setInt32(0, a.peer, true);
    if (a.role === "rejoindre") {
      this.hote(a.code)?.send(sortie);
      return;
    }
    if (vers > 0) {
      for (const s of this.ctx.getWebSockets(`p:${a.code}:${vers}`)) if (actif(s)) s.send(sortie);
      return;
    }
    for (const s of this.joueurs(a.code)) {
      if (vers < 0 && s.deserializeAttachment().peer === -vers) continue;
      s.send(sortie);
    }
  }

  // Connexion fermée : un hôte ferme sa partie pour tous ; un joueur est retiré chez l'hôte.
  depart(ws) {
    const a = ws.deserializeAttachment();
    if (!a || !a.admis || a.parti) return;
    a.parti = true;
    try { ws.serializeAttachment(a); } catch {}
    if (a.role === "hote") {
      for (const s of this.joueurs(a.code)) {
        try { s.send(JSON.stringify({ t: "fermee" })); } catch {}
        const b = s.deserializeAttachment();
        b.parti = true;
        try { s.serializeAttachment(b); } catch {}
      }
      this.diffuserParties();
    } else if (a.role === "rejoindre") {
      this.hote(a.code)?.send(JSON.stringify({ t: "depart", id: a.peer }));
      this.diffuserParties();
    }
  }

  async webSocketClose(ws, code, reason) {
    this.depart(ws);
    try { ws.close(1000, "fin"); } catch {}
  }

  async webSocketError(ws) {
    this.depart(ws);
  }
}
