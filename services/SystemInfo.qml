pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Informations système (Paramètres → À propos). Une seule passe de fastfetch (JSON),
// plus les versions d'Hyprland, de Quickshell et du rice, les écrans (noms de sortie
// d'Hyprland) et la santé de la batterie. Lancé à l'ouverture de la page et par
// « Actualiser », jamais au démarrage ni en boucle.
Singleton {
    id: root

    property bool loading: false
    property bool loaded: false
    // fastfetch absent ou JSON illisible
    property bool unavailable: false

    property string hostName: ""
    property string osName: ""
    property string kernel: ""
    property real uptime: 0
    property var cpu: null
    property var gpus: []
    property var memory: null
    property var swap: null
    property var disks: []
    property var displays: []
    property var packages: []
    property int packageCount: 0
    property string hyprland: ""
    property string quickshell: ""
    property string riceCommit: ""
    property string riceDate: ""
    // { health (%), cycles } ou null
    property var battery: null

    function refresh(): void {
        if (probe.running)
            return;
        loading = true;
        probe.running = true;
    }

    // ── Formats ─────────────────────────────────────────────────────────────

    function num(v: real, digits: int): string {
        return v.toLocaleString(Qt.locale("fr_FR"), "f", digits).replace(/ | /g, " ");
    }

    // Nombre court : 1 décimale sous 10, entier au-delà
    function short(v: real): string {
        return num(v, v < 10 && Math.round(v * 10) % 10 !== 0 ? 1 : 0);
    }

    // Mémoire en unités binaires (Gio), disques en unités décimales (Go, To)
    function gib(bytes: real): string {
        return `${short(bytes / 1073741824)} Gio`;
    }

    function gb(bytes: real): string {
        return bytes >= 1e12 ? `${short(bytes / 1e12)} To` : `${short(bytes / 1e9)} Go`;
    }

    function duration(ms: real): string {
        const min = Math.floor(ms / 60000);
        const d = Math.floor(min / 1440), h = Math.floor(min % 1440 / 60), m = min % 60;
        if (d > 0)
            return h > 0 ? `${d} j ${h} h` : `${d} j`;
        if (h > 0)
            return m > 0 ? `${h} h ${String(m).padStart(2, "0")}` : `${h} h`;
        return `${m} min`;
    }

    readonly property string uptimeText: uptime > 0 ? duration(uptime) : ""

    readonly property string cpuSubtitle: {
        if (!cpu)
            return "";
        const parts = [];
        if (cpu.cores > 0)
            parts.push(`${cpu.cores} cœurs` + (cpu.threads > cpu.cores ? `, ${cpu.threads} threads` : ""));
        if (cpu.ghz > 0)
            parts.push(`${num(cpu.ghz, 1)} GHz`);
        return parts.join(" · ");
    }

    function gpuSubtitle(g: var): string {
        return [g.driver, g.kind].filter(x => x).join(" · ");
    }

    function displayText(d: var): string {
        return `${d.name} · ${d.width} × ${d.height}${d.hz > 0 ? ` à ${Math.round(d.hz)} Hz` : ""}`;
    }

    function diskText(d: var): string {
        return `${gb(d.free)} libres sur ${gb(d.total)}`;
    }

    // Résumé pour le presse-papier : nom de la machine, OS, matériel et versions.
    // Ni nom d'utilisateur, ni adresse réseau, ni numéro de série.
    readonly property string summary: {
        const out = [];
        out.push(`${hostName || "Machine"} (${Config.machine === "portable" ? "portable" : "PC fixe"})`);
        out.push(`OS : ${osName}${kernel ? ` · noyau ${kernel}` : ""}`);
        if (cpu)
            out.push(`Processeur : ${cpu.name}${cpuSubtitle ? ` (${cpuSubtitle})` : ""}`);
        for (const g of gpus)
            out.push(`Carte graphique : ${g.name}${gpuSubtitle(g) ? ` (${gpuSubtitle(g)})` : ""}`);
        if (memory)
            out.push(`Mémoire : ${gib(memory.total)}`);
        for (const d of displays)
            out.push(`Écran : ${displayText(d)}`);
        for (const d of disks)
            out.push(`Stockage : ${d.mount} (${d.fs}) · ${diskText(d)}`);
        if (battery)
            out.push(`Batterie : santé ${battery.health} %${battery.cycles > 0 ? `, ${battery.cycles} cycles` : ""}`);
        const soft = [];
        if (hyprland)
            soft.push(`Hyprland ${hyprland}`);
        if (quickshell)
            soft.push(`Quickshell ${quickshell}`);
        if (riceCommit)
            soft.push(`frost ${riceCommit} (${riceDate})`);
        if (soft.length > 0)
            out.push(soft.join(" · "));
        if (packageCount > 0)
            out.push(`Paquets : ${packages.map(p => `${p.count} ${p.label}`).join(", ")}`);
        return out.join("\n");
    }

    function copy(): void {
        Quickshell.execDetached(["wl-copy", "--", summary]);
        Feedback.toast("Informations copiées", "copy");
    }

    // ── Lecture ─────────────────────────────────────────────────────────────

    readonly property var managerLabels: ({ pacman: "pacman", flatpakSystem: "Flatpak", flatpakUser: "Flatpak", appimage: "AppImage", snap: "Snap", nixSystem: "Nix", nixUser: "Nix", nixDefault: "Nix", brew: "Homebrew", brewCask: "Homebrew" })

    function parse(text: string): void {
        // Sections « @@nom » écrites par le script
        const parts = {};
        let name = "";
        for (const line of text.split("\n")) {
            const m = line.match(/^@@(\w+)$/);
            if (m) {
                name = m[1];
                parts[name] = "";
            } else if (name !== "")
                parts[name] += line + "\n";
        }

        let ff = null;
        try {
            ff = JSON.parse(parts.ff ?? "");
        } catch (e) {
            ff = null;
        }
        unavailable = !Array.isArray(ff);
        const mod = {};
        if (!unavailable)
            for (const m of ff)
                if (m && m.result !== undefined)
                    mod[m.type] = m.result;

        hostName = mod.Title?.hostName ?? "";
        osName = mod.OS?.prettyName || mod.OS?.name || "";
        kernel = mod.Kernel?.release ?? "";
        uptime = mod.Uptime?.uptime ?? 0;

        const c = mod.CPU;
        cpu = c ? {
            name: (c.cpu ?? "").replace(/\s+\d+-Core Processor$/i, "").trim(),
            cores: c.cores?.physical ?? 0,
            threads: c.cores?.logical ?? 0,
            ghz: (c.frequency?.max || c.frequency?.base || 0) / 1000
        } : null;

        const kinds = { Discrete: "dédiée", Integrated: "intégrée", Virtual: "virtuelle" };
        gpus = (mod.GPU ?? []).map(g => ({ name: g.name ?? "", driver: g.driver ?? "", kind: kinds[g.type] ?? "" })).filter(g => g.name !== "");

        memory = mod.Memory?.total ? { total: mod.Memory.total, used: mod.Memory.used ?? 0 } : null;
        const sw = (mod.Swap ?? []).reduce((a, s) => ({ total: a.total + (s.total ?? 0), used: a.used + (s.used ?? 0) }), { total: 0, used: 0 });
        swap = sw.total > 0 ? sw : null;

        // Vrais volumes : pas de systèmes virtuels, de partitions de démarrage, de
        // petits volumes ni de sous-volumes btrfs (un seul « / » par partition)
        const virtualFs = ["tmpfs", "devtmpfs", "efivarfs", "squashfs", "overlay", "ramfs", "proc", "sysfs", "fuse.portal"];
        const seen = new Set();
        disks = (mod.Disk ?? []).filter(d => {
            const mp = d.mountpoint ?? "";
            const total = d.bytes?.total ?? 0;
            if (virtualFs.includes(d.filesystem) || /^\/(boot|efi)(\/|$)/.test(mp) || total < 1e9)
                return false;
            if ((d.volumeType ?? []).includes("Subvolume"))
                return false;
            const src = d.mountFrom || mp;
            if (seen.has(src))
                return false;
            seen.add(src);
            return true;
        }).sort((a, b) => (a.mountpoint === "/" ? -1 : b.mountpoint === "/" ? 1 : a.mountpoint.localeCompare(b.mountpoint))).map(d => ({
            mount: d.mountpoint,
            label: d.name ?? "",
            fs: (d.filesystem ?? "").replace(/^ntfs3?$/, "NTFS").replace(/^fuseblk$/, "NTFS").replace(/^vfat$/, "FAT32"),
            total: d.bytes.total,
            free: d.bytes.free ?? Math.max(0, d.bytes.total - (d.bytes.used ?? 0)),
            used: (d.bytes.total - (d.bytes.free ?? d.bytes.total - (d.bytes.used ?? 0))) / d.bytes.total
        }));

        // Écrans : noms de sortie d'Hyprland (HDMI-A-1), sinon ceux de fastfetch
        let mons = [];
        try {
            mons = JSON.parse(parts.mon ?? "").filter(m => !m.disabled).map(m => ({ name: m.name, width: m.width, height: m.height, hz: m.refreshRate ?? 0, model: m.model ?? "" }));
        } catch (e) {
            mons = (mod.Display ?? []).map(d => ({ name: d.name ?? "", width: d.output?.width ?? 0, height: d.output?.height ?? 0, hz: d.output?.refreshRate ?? 0, model: "" }));
        }
        displays = mons;

        const pk = mod.Packages ?? {};
        const byLabel = {};
        for (const k in pk) {
            if (k === "all" || !(pk[k] > 0))
                continue;
            const l = managerLabels[k] ?? k;
            byLabel[l] = (byLabel[l] ?? 0) + pk[k];
        }
        packages = Object.keys(byLabel).map(l => ({ label: l, count: byLabel[l] })).sort((a, b) => b.count - a.count);
        packageCount = pk.all ?? packages.reduce((a, p) => a + p.count, 0);

        try {
            hyprland = (JSON.parse(parts.hypr ?? "").tag ?? "").replace(/^v/, "");
        } catch (e) {
            hyprland = "";
        }
        quickshell = (parts.qs ?? "").match(/Quickshell\s+(\S+)/)?.[1] ?? "";
        const git = (parts.git ?? "").trim().split(" ");
        riceCommit = git[0] ?? "";
        riceDate = git[1] ?? "";

        const bat = {};
        for (const line of (parts.bat ?? "").split("\n")) {
            const [k, v] = line.split("=");
            if (k && v !== undefined && v.trim() !== "")
                bat[k] = Number(v);
        }
        const full = bat.energy_full || bat.charge_full || 0;
        const design = bat.energy_full_design || bat.charge_full_design || 0;
        battery = full > 0 && design > 0 ? { health: Math.round(Math.min(100, full / design * 100)), cycles: bat.cycle_count ?? 0 } : null;

        loaded = true;
    }

    Process {
        id: probe

        command: ["sh", "-c", `if command -v fastfetch >/dev/null 2>&1; then
  echo @@ff; fastfetch --format json -s title:os:host:kernel:uptime:packages:display:cpu:gpu:memory:swap:disk:battery 2>/dev/null
fi
echo @@hypr; hyprctl version -j 2>/dev/null
echo @@mon; hyprctl monitors -j 2>/dev/null
echo @@qs; qs --version 2>/dev/null | head -n1
echo @@git; git -C "$1" log -1 --format='%h %cs' 2>/dev/null
echo @@bat
for b in /sys/class/power_supply/BAT*; do
  [ -d "$b" ] || continue
  for f in energy_full energy_full_design charge_full charge_full_design cycle_count; do
    [ -r "$b/$f" ] && printf '%s=%s\\n' "$f" "$(cat "$b/$f")"
  done
  break
done
exit 0`, "sh", Quickshell.shellDir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.parse(text);
                root.loading = false;
            }
        }
        onExited: (code, status) => {
            if (root.loading && code !== 0) {
                root.loading = false;
                root.unavailable = true;
            }
        }
    }
}
