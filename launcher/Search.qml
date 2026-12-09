pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// Recherche du launcher : floue, insensible aux accents et à la casse.
// Préfixes : « > » commandes, « = » calcul, « : » emoji, « ? » web.
Singleton {
    id: root

    property var emoji: []
    property bool emojiLoaded: false
    property var kaomoji: []
    // Lancements par appli : { id: { count, last (ms) } }, dans ~/.local/state
    property var usage: ({})

    // « Frecency » : nombre de lancements pondéré par l'ancienneté du dernier
    function frecency(id: string): real {
        const u = usage[id];
        if (!u)
            return 0;
        const days = (Date.now() - u.last) / 86400000;
        const recent = days < 1 ? 4 : days < 7 ? 2 : days < 30 ? 1 : 0.5;
        return u.count * recent;
    }

    function recordLaunch(id: string): void {
        const u = Object.assign({}, usage);
        u[id] = { count: (u[id]?.count ?? 0) + 1, last: Date.now() };
        usage = u;
        usageFile.setText(JSON.stringify(u));
    }

    function norm(s: string): string {
        return (s ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
    }

    // Préfixe > début de mot > sous-chaîne > sous-séquence ; 0 = pas de correspondance
    function score(query: string, text: string): real {
        const t = norm(text);
        if (query === "")
            return 1;
        if (t === "")
            return 0;
        const i = t.indexOf(query);
        if (i === 0)
            return 100 - Math.min(t.length, 50) * 0.1;
        if (i > 0)
            return (" -_.".includes(t[i - 1]) ? 80 : 60) - Math.min(i, 20) * 0.2;
        let from = 0, last = -1, gaps = 0;
        for (const ch of query) {
            const f = t.indexOf(ch, from);
            if (f < 0)
                return 0;
            if (last >= 0)
                gaps += f - last - 1;
            last = f;
            from = f + 1;
        }
        return Math.max(1, 40 - gaps * 2);
    }

    function apps(query: string): var {
        const q = norm(query.trim());
        const all = DesktopEntries.applications.values.filter(e => !e.noDisplay);
        if (q === "")
            // Les plus utilisées / récentes d'abord, puis les autres par ordre alphabétique
            return all.map(e => ({
                        e,
                        f: frecency(e.id)
                    })).sort((a, b) => b.f - a.f || a.e.name.localeCompare(b.e.name, "fr")).map(r => appItem(r.e));
        // Petit bonus d'usage : départage les correspondances proches sans écraser la pertinence
        return all.map(e => ({
                    e,
                    s: Math.max(score(q, e.name), score(q, e.genericName) * 0.8, Math.max(0, ...e.keywords.map(k => score(q, k))) * 0.7, score(q, e.id) * 0.6)
                })).filter(r => r.s > 0).map(r => ({
                    e: r.e,
                    s: r.s + Math.min(10, Math.log2(1 + frecency(r.e.id)) * 2)
                })).sort((a, b) => b.s - a.s).slice(0, 30).map(r => appItem(r.e));
    }

    function appItem(e: var): var {
        return {
            kind: "app",
            title: e.name,
            subtitle: e.genericName || e.comment || "",
            appIcon: Quickshell.iconPath(e.icon, "application-x-executable"),
            run: () => {
                Panels.close();
                root.recordLaunch(e.id);
                e.execute();
            }
        };
    }

    // `strict` : seulement les commandes dont un mot-clé ou le nom correspond vraiment
    function commands(query: string, strict: bool): var {
        const q = norm(query.trim());
        return Commands.list.map(c => ({
                    c,
                    s: Math.max(score(q, c.name), ...c.keywords.map(k => score(q, k)))
                })).filter(r => r.s >= (strict ? 60 : 1)).sort((a, b) => b.s - a.s).map(r => ({
                    kind: "command",
                    title: r.c.name,
                    subtitle: "",
                    icon: r.c.icon,
                    run: r.c.run
                }));
    }

    // Virgule décimale acceptée, résultat au format français ; Entrée copie
    function calc(expr: string): var {
        const src = expr.replace(/,/g, ".").replace(/[×x]/g, "*").replace(/÷/g, "/").replace(/\^/g, "**").trim();
        if (src === "" || !/^[0-9+\-*/%().\s]+$/.test(src))
            return [];
        let value;
        try {
            value = Function(`"use strict"; return (${src});`)();
        } catch (e) {
            return [];
        }
        if (typeof value !== "number" || !isFinite(value))
            return [];
        const rounded = Math.round(value * 1e10) / 1e10;
        const decimals = (String(rounded).split(".")[1] ?? "").length;
        const shown = rounded.toLocaleString(Qt.locale("fr_FR"), "f", decimals);
        const copied = String(rounded).replace(".", ",");
        return [{
            kind: "calc",
            title: shown,
            subtitle: "Entrée pour copier",
            icon: "calculator",
            run: () => {
                Panels.close();
                Quickshell.execDetached(["wl-copy", copied]);
                Feedback.toast(`${copied} copié`, "clipboard");
            }
        }];
    }

    // Recherche web dans le navigateur par défaut (Paramètres → Applis), et ouverture
    // directe d'une adresse (« github.com », « https://… »)
    readonly property var engines: [
        { id: "duckduckgo", label: "DuckDuckGo", url: "https://duckduckgo.com/?q=" },
        { id: "google", label: "Google", url: "https://www.google.com/search?q=" },
        { id: "startpage", label: "Startpage", url: "https://www.startpage.com/do/search?q=" },
        { id: "brave", label: "Brave", url: "https://search.brave.com/search?q=" },
        { id: "qwant", label: "Qwant", url: "https://www.qwant.com/?q=" },
        { id: "ecosia", label: "Ecosia", url: "https://www.ecosia.org/search?q=" }
    ]
    readonly property var engine: engines.find(e => e.id === Config.state.searchEngine) ?? engines[0]

    function web(query: string): var {
        const q = query.trim();
        if (q === "")
            return [];
        const out = [];
        // Adresse : un point, pas d'espace, une extension plausible
        if (/^(https?:\/\/)?[\w-]+(\.[\w-]+)*\.[a-z]{2,}(:\d+)?(\/\S*)?$/i.test(q)) {
            const url = /^https?:\/\//i.test(q) ? q : `https://${q}`;
            out.push({
                kind: "web",
                title: `Ouvrir ${q.replace(/^https?:\/\//i, "")}`,
                subtitle: url,
                icon: "globe",
                run: () => {
                    Panels.close();
                    Qt.openUrlExternally(url);
                }
            });
        }
        out.push({
            kind: "web",
            title: `Rechercher « ${q} »`,
            subtitle: `Sur ${engine.label}`,
            icon: "search",
            run: () => {
                Panels.close();
                Qt.openUrlExternally(engine.url + encodeURIComponent(q));
            }
        });
        return out;
    }

    function emojis(query: string): var {
        const words = norm(query).split(/\s+/).filter(w => w !== "");
        return emoji.filter(e => words.every(w => e.search.includes(w))).slice(0, 60).map(e => ({
                    kind: "emoji",
                    title: e.name,
                    subtitle: "",
                    glyph: e.glyph,
                    // Copié, puis tapé dans l'appli qui reprend le clavier à la fermeture
                    run: () => {
                        Panels.close();
                        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy; sleep 0.25; wtype -- \"$1\"", "sh", e.glyph]);
                    }
                }));
    }

    // Kaomoji : affichés en entier dans le titre, mots-clés en sous-titre
    function kaomojis(query: string): var {
        const words = norm(query).split(/\s+/).filter(w => w !== "");
        return kaomoji.filter(k => words.every(w => k.search.includes(w))).slice(0, 40).map(k => ({
                    kind: "kaomoji",
                    title: k.glyph,
                    subtitle: k.words,
                    icon: "smile",
                    run: () => {
                        Panels.close();
                        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy; sleep 0.25; wtype -- \"$1\"", "sh", k.glyph]);
                    }
                }));
    }

    FileView {
        id: usageFile

        path: Quickshell.statePath("app-usage.json")
        printErrors: false
        onLoaded: {
            try {
                root.usage = JSON.parse(text());
            } catch (e) {
                root.usage = {};
            }
        }
    }

    // Données reprises du script fuzzel-emoji.sh d'end-4 : « emoji nom mots-clés ».
    // Chargées à la première utilisation du launcher (singleton créé à ce moment-là).
    FileView {
        path: Quickshell.shellPath("launcher/emoji.txt")
        onLoaded: {
            root.emoji = text().split("\n").filter(l => l !== "").map(l => {
                const sp = l.indexOf(" ");
                const rest = l.slice(sp + 1);
                return {
                    glyph: l.slice(0, sp),
                    name: rest.split(/\s+/).slice(0, 6).join(" "),
                    search: root.norm(rest)
                };
            });
            root.emojiLoaded = true;
        }
    }

    // « kaomoji<TAB>mots-clés »
    FileView {
        path: Quickshell.shellPath("launcher/kaomoji.txt")
        onLoaded: {
            root.kaomoji = text().split("\n").filter(l => l.includes("\t")).map(l => {
                const [glyph, words] = l.split("\t");
                return {
                    glyph,
                    words,
                    search: root.norm(words)
                };
            });
        }
    }
}
