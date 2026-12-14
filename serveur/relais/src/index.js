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

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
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
    return env.RELAIS.get(env.RELAIS.idFromName("monde")).fetch(request);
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

  async fetch(request) {
    const url = new URL(request.url);
    const role = url.searchParams.get("role");
    const ip = request.headers.get("CF-Connecting-IP") || "local";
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
    const tags = ["ip:" + ip];
    const piece = { role, admis: false };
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
      const chat = (await this.ctx.storage.get("chat")) ?? [];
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
    const ligne = { nom: a.nom, texte, heure: now };
    const chat = (await this.ctx.storage.get("chat")) ?? [];
    chat.push(ligne);
    await this.ctx.storage.put("chat", chat.slice(-HISTORIQUE));
    const msg = JSON.stringify({ t: "chat", ...ligne });
    for (const s of this.ctx.getWebSockets("salle")) if (actif(s)) s.send(msg);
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
