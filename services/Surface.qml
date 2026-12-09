pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.theme

// Surface « blob » (BLOB_SPEC) : la barre et les éléments qui en sortent (îlot, popups,
// volet, et le lanceur qui monte du bas de l'écran) forment un seul tracé, avec un
// arrondi inversé à chaque contact avec la barre ou un bord de l'écran. Les éléments se
// déclarent par un SurfaceItem (components/) dont la géométrie est liée à leurs
// propriétés animées ; la barre (bar/Bar.qml) dessine le remplissage, le contour et le
// flou à partir de geometry().
Singleton {
    id: root

    // Réglages (Paramètres → Verre et animations)
    readonly property bool enabled: Config.state.blobSurface
    readonly property bool bottomCorners: Config.state.frameBottomCorners
    // Rayon des arrondis inversés : celui des fenêtres, pour s'emboîter dans leur coin
    readonly property real radius: Config.state.windowRounding

    // SurfaceItem déclarés (tous écrans)
    property var items: []

    function register(item: var): void {
        if (!items.includes(item))
            items = items.concat([item]);
    }

    function unregister(item: var): void {
        items = items.filter(i => i !== item);
    }

    // Mode attaché possible sur cet écran : réglage actif et barre visible. Une fenêtre en
    // plein écran passe au-dessus de la couche Top (la surface), pas de l'Overlay (contenu) :
    // les panneaux reprennent alors leur carte flottante.
    function attachedOn(scr: ShellScreen): bool {
        return enabled && !!scr && !fullscreenOn(scr);
    }

    // Une fenêtre en vrai plein écran sur le bureau affiché de cet écran
    function fullscreenOn(scr: ShellScreen): bool {
        return !!scr && Idle.fullscreenOnMonitor(Hyprland.monitorFor(scr));
    }

    function n(v: real): string {
        return (Math.round(v * 100) / 100).toString();
    }

    // Arrondi inversé au point de contact (x, y), qui s'étend vers (dx, dy) : carré r × r
    // moins le quart de disque centré en (x + dx·r, y + dy·r). Toujours tracé dans le sens
    // horaire (à l'écran), comme les rectangles : les sous-tracés qui se chevauchent
    // s'additionnent avec la règle WindingFill au lieu de se percer.
    function filletPath(f: var): string {
        const { x, y, dx, dy, r } = f;
        const a = `${n(x + dx * r)},${n(y)}`, b = `${n(x)},${n(y + dy * r)}`;
        return dx * dy > 0 ? `M${n(x)},${n(y)} L${a} A${n(r)},${n(r)} 0 0 0 ${b} Z ` : `M${n(x)},${n(y)} L${b} A${n(r)},${n(r)} 0 0 0 ${a} Z `;
    }

    // Rectangle à coins arrondis indépendants, sens horaire
    function rectPath(q: var): string {
        const { x, y, w, h, tl, tr, br, bl } = q;
        const arc = (r, px, py) => r > 0 ? `A${n(r)},${n(r)} 0 0 1 ${n(px)},${n(py)} ` : "";
        return `M${n(x + tl)},${n(y)} L${n(x + w - tr)},${n(y)} ${arc(tr, x + w, y + tr)}L${n(x + w)},${n(y + h - br)} ${arc(br, x + w - br, y + h)}L${n(x + bl)},${n(y + h)} ${arc(bl, x, y + h - bl)}L${n(x)},${n(y + tl)} ${arc(tl, x + tl, y)}Z `;
    }

    // Géométrie d'un écran de W × H : { rects, fillets, fill, outline }.
    // Tout est en coordonnées de l'écran (la fenêtre de surface le couvre entièrement).
    function geometry(scr: ShellScreen, W: real, H: real): var {
        const B = Theme.barHeight;
        const R = radius;
        const rects = [{ x: 0, y: 0, w: W, h: B, tl: 0, tr: 0, br: 0, bl: 0 }];
        const fillets = [];
        const els = [];
        if (!enabled)
            return { rects, fillets, fill: "", outline: "" };

        for (const it of items) {
            if (it.screen !== scr || !it.active || it.width < 0.5 || it.height < 0.5)
                continue;
            const x = it.x, y = it.y, w = it.width, h = it.height;
            const top = y <= B + 0.5, bottom = y + h >= H - 0.5;
            const left = x <= 0.5, right = x + w >= W - 0.5;
            // Coins libres arrondis ; ceux qui touchent la barre ou un bord restent carrés
            const c = Math.max(0, Math.min(it.radius, h / 2, w / 2));
            const corner = (a, b) => a || b ? 0 : c;
            rects.push({ x, y, w, h, tl: corner(top, left), tr: corner(top, right), br: corner(bottom, right), bl: corner(bottom, left) });
            // Contre la barre ou le bas : borné par l'élément encore petit
            const rIn = Math.max(0, Math.min(R, w, h));
            // Prolongement du bord de l'écran sous un élément collé à un côté
            const rEdge = Math.max(0, Math.min(R, w));
            const e = { x, y, w, h, top, bottom, left, right, c, rIn, rEdge, opening: it.opening };
            if (top && !left)
                fillets.push({ x, y: B, dx: -1, dy: 1, r: rIn });
            if (top && !right)
                fillets.push({ x: x + w, y: B, dx: 1, dy: 1, r: rIn });
            if (bottom && !left)
                fillets.push({ x, y: H, dx: -1, dy: -1, r: rIn });
            if (bottom && !right)
                fillets.push({ x: x + w, y: H, dx: 1, dy: -1, r: rIn });
            if (right && !bottom)
                fillets.push({ x: W, y: y + h, dx: -1, dy: 1, r: rEdge });
            if (left && !bottom)
                fillets.push({ x: 0, y: y + h, dx: 1, dy: 1, r: rEdge });
            els.push(e);
        }

        // Arrondis de la barre contre les bords. Un popup collé à un côté les remplace par
        // le sien, sous lui (même arrondi, descendu de sa hauteur). Le volet, qui descend
        // jusqu'en bas, les recouvre : on les garde pour l'entrée en glissement.
        const leftTaken = els.some(e => e.top && e.left && !e.bottom);
        const rightTaken = els.some(e => e.top && e.right && !e.bottom);
        if (!leftTaken)
            fillets.push({ x: 0, y: B, dx: 1, dy: 1, r: R });
        if (!rightTaken)
            fillets.push({ x: W, y: B, dx: -1, dy: 1, r: R });
        const bottomLeftTaken = els.some(e => e.bottom && e.left);
        const bottomRightTaken = els.some(e => e.bottom && e.right);
        if (bottomCorners && !bottomLeftTaken)
            fillets.push({ x: 0, y: H, dx: 1, dy: -1, r: R });
        if (bottomCorners && !bottomRightTaken)
            fillets.push({ x: W, y: H, dx: -1, dy: -1, r: R });

        const fill = rects.map(rectPath).join("") + fillets.filter(f => f.r > 0.01).map(filletPath).join("");

        return { rects, fillets, fill, outline: outlinePath(els, W, H, B, R, leftTaken, rightTaken, bottomLeftTaken, bottomRightTaken) };
    }

    // Liseré : un tracé ouvert le long du bord inférieur de l'union, décalé d'un
    // demi-pixel vers l'intérieur pour qu'un trait de 1 px tombe sur une ligne de pixels.
    // Seuls les éléments en haut sont suivis (îlot, popups, volet). Deux éléments qui se
    // chevauchent (transition d'un panneau à l'autre) : seul celui qui s'ouvre est tracé.
    function outlinePath(els: var, W: real, H: real, B: real, R: real, leftTaken: bool, rightTaken: bool, blTaken: bool, brTaken: bool): string {
        const h0 = 0.5;
        const y0 = B - h0;
        const A = (r, sweep, px, py) => r > 0.01 ? `A${n(r)},${n(r)} 0 0 ${sweep} ${n(px)},${n(py)} ` : `L${n(px)},${n(py)} `;

        let list = els.filter(e => e.top && !e.left).sort((a, b) => a.x - b.x);
        const kept = [];
        for (const e of list) {
            const clash = kept.findIndex(k => e.x < k.x + k.w && k.x < e.x + e.w);
            if (clash < 0)
                kept.push(e);
            else if (e.opening && !kept[clash].opening)
                kept[clash] = e;
        }
        list = kept.sort((a, b) => a.x - b.x);

        // Départ : bord gauche, sous l'arrondi de la barre
        let d = leftTaken ? `M0,${n(y0)} ` : `M${n(-h0)},${n(B + R)} ${A(R + h0, 1, R, y0)}`;
        let ended = false;
        for (const e of list) {
            const { x, w, h, rIn: r, c } = e;
            const yb = e.y + h;
            d += `L${n(x - r)},${n(y0)} ${A(r + h0, 1, x + h0, B + r)}`;
            if (e.bottom) {
                // Volet : descend jusqu'en bas de l'écran
                d += `L${n(x + h0)},${n(H - r)} ${A(r + h0, 1, x - r, H + h0)}`;
                ended = true;
                break;
            }
            const cc = Math.max(0, c - h0);
            d += `L${n(x + h0)},${n(yb - c)} ${A(cc, 0, x + c, yb - h0)}`;
            if (e.right) {
                const re = e.rEdge;
                d += `L${n(W - re)},${n(yb - h0)} ${A(re + h0, 1, W + h0, yb + re)}`;
                ended = true;
                break;
            }
            d += `L${n(x + w - c)},${n(yb - h0)} ${A(cc, 0, x + w - h0, yb - c)}`;
            d += `L${n(x + w - h0)},${n(B + r)} ${A(r + h0, 1, x + w + r, y0)}`;
        }
        if (!ended)
            d += rightTaken ? `L${n(W)},${n(y0)} ` : `L${n(W - R)},${n(y0)} ${A(R + h0, 1, W + h0, B + R)}`;

        // Éléments qui montent du bas (lanceur) : leur propre trait, d'un arrondi inversé
        // à l'autre en passant par les coins du haut
        for (const e of els.filter(e => e.bottom && !e.top && !e.left && !e.right)) {
            const { x, y, w, rIn: r, c } = e;
            const cc = Math.max(0, c - h0);
            d += `M${n(x - r)},${n(H + h0)} ${A(r + h0, 0, x + h0, H - r)}`;
            d += `L${n(x + h0)},${n(y + c)} ${A(cc, 1, x + c, y + h0)}`;
            d += `L${n(x + w - c)},${n(y + h0)} ${A(cc, 1, x + w - h0, y + c)}`;
            d += `L${n(x + w - h0)},${n(H - r)} ${A(r + h0, 0, x + w + r, H + h0)}`;
        }

        // Coins du bas (option) : leur propre trait
        if (bottomCorners && !blTaken)
            d += `M${n(-h0)},${n(H - R)} ${A(R + h0, 0, R, H + h0)}`;
        if (bottomCorners && !brTaken)
            d += `M${n(W - R)},${n(H + h0)} ${A(R + h0, 0, W + h0, H - R)}`;
        return d;
    }
}
