pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Météo Open-Meteo (SPEC §5.5), sans clé. Coordonnées dans la config machine,
// rafraîchie toutes les 30 min, cache disque pour l'affichage au démarrage.
Singleton {
    id: root

    readonly property bool enabled: Config.hasWeather
    readonly property string label: Config.weather.label ?? ""
    readonly property bool imperial: Config.state.weatherUnits === "imperial"
    readonly property string windUnit: imperial ? "mph" : "km/h"
    // Change de ville ou d'unités : nouvelle requête
    readonly property string query: enabled ? `${Config.weather.lat},${Config.weather.lon},${imperial}` : ""
    // Recherche de ville (Paramètres → Date, heure et météo) : [{ label, detail, lat, lon }]
    property var places: []
    readonly property bool searching: geocoder.running
    property var data: null
    // Heure de la dernière réponse d'Open-Meteo (vide tant qu'on affiche le cache)
    property string updated: ""
    readonly property bool available: enabled && data !== null

    readonly property var current: data?.current ?? null
    readonly property bool isDay: (current?.is_day ?? 1) === 1
    readonly property int temp: Math.round(current?.temperature_2m ?? 0)
    readonly property int feels: Math.round(current?.apparent_temperature ?? 0)
    readonly property int code: current?.weather_code ?? 0
    readonly property string icon: iconFor(code, isDay)
    readonly property string condition: conditionFor(code)
    readonly property int wind: Math.round(current?.wind_speed_10m ?? 0)
    readonly property int humidity: Math.round(current?.relative_humidity_2m ?? 0)
    readonly property int todayMin: Math.round(data?.daily?.temperature_2m_min?.[0] ?? 0)
    readonly property int todayMax: Math.round(data?.daily?.temperature_2m_max?.[0] ?? 0)
    readonly property int rainChance: Math.round(data?.daily?.precipitation_probability_max?.[0] ?? 0)

    readonly property int windDir: Math.round(current?.wind_direction_10m ?? 0)
    readonly property string windCardinal: ["N", "NE", "E", "SE", "S", "SO", "O", "NO"][Math.round(windDir / 45) % 8]
    readonly property string sunset: {
        const s = data?.daily?.sunset?.[0];
        return s ? TimeFormat.time(new Date(s), false) : "";
    }

    // Heure ronde pour les créneaux : « 15h » (ou « 3 PM » en 12 h)
    function hourLabel(d: date): string {
        return TimeFormat.h24 ? `${d.getHours()}h` : Qt.formatTime(d, "h AP");
    }

    // 7 prochaines heures : [{ time, temp, icon, rain }]
    readonly property var hours: {
        const h = data?.hourly;
        if (!h)
            return [];
        const now = Date.now();
        const out = [];
        for (let i = 0; i < h.time.length && out.length < 7; i++) {
            const t = new Date(h.time[i]);
            if (t.getTime() > now)
                out.push({ time: hourLabel(t), temp: Math.round(h.temperature_2m[i]), icon: iconFor(h.weather_code[i], (h.is_day?.[i] ?? 1) === 1), rain: Math.round(h.precipitation_probability?.[i] ?? 0) });
        }
        return out;
    }

    // 7 jours, aujourd'hui compris : [{ day, icon, condition, min, max, rain }]
    readonly property var days: {
        const d = data?.daily;
        if (!d)
            return [];
        const out = [];
        for (let i = 0; i < d.time.length && out.length < 7; i++) {
            const name = Qt.locale("fr_FR").toString(new Date(d.time[i] + "T12:00"), "ddd").replace(".", "");
            out.push({ day: i === 0 ? "Auj" : name.charAt(0).toUpperCase() + name.slice(1), icon: iconFor(d.weather_code[i], true), condition: conditionFor(d.weather_code[i]), min: Math.round(d.temperature_2m_min[i]), max: Math.round(d.temperature_2m_max[i]), rain: Math.round(d.precipitation_probability_max?.[i] ?? 0) });
        }
        return out;
    }
    // Bornes de la semaine, pour les barres min/max
    readonly property int weekMin: days.length > 0 ? Math.min(...days.map(d => d.min)) : todayMin
    readonly property int weekMax: days.length > 0 ? Math.max(...days.map(d => d.max)) : todayMax

    // Résumé court : « Averses jusqu’à 17h », sinon la condition actuelle
    readonly property string outlook: {
        const h = data?.hourly;
        if (!h)
            return condition;
        const now = Date.now();
        let seen = 0;
        for (let i = 0; i < h.time.length && seen < 12; i++) {
            const t = new Date(h.time[i]);
            if (t.getTime() <= now)
                continue;
            seen++;
            if (conditionFor(h.weather_code[i]) !== condition)
                return seen === 1 ? `${condition}, puis ${conditionFor(h.weather_code[i]).toLowerCase()}` : `${condition} jusqu’à ${hourLabel(t)}`;
        }
        return condition;
    }

    function conditionFor(c: int): string {
        if (c === 0)
            return "Ciel dégagé";
        if (c <= 2)
            return "Peu nuageux";
        if (c === 3)
            return "Couvert";
        if (c <= 48)
            return "Brouillard";
        if (c <= 57)
            return "Bruine";
        if (c <= 67)
            return "Pluie";
        if (c <= 77)
            return "Neige";
        if (c <= 82)
            return "Averses";
        if (c <= 86)
            return "Averses de neige";
        return "Orage";
    }

    function iconFor(c: int, day: bool): string {
        if (c === 0)
            return day ? "sun" : "moon";
        if (c <= 2)
            return day ? "cloud-sun" : "cloud-moon";
        if (c === 3)
            return "cloud";
        if (c <= 48)
            return "cloud-fog";
        if (c <= 57)
            return "cloud-drizzle";
        if (c <= 67 || (c >= 80 && c <= 82))
            return "cloud-rain";
        if (c <= 77 || c === 85 || c === 86)
            return "cloud-snow";
        return "cloud-lightning";
    }

    function refresh(): void {
        if (!enabled || fetcher.running)
            return;
        const w = Config.weather;
        const units = imperial ? "&temperature_unit=fahrenheit&wind_speed_unit=mph" : "";
        const url = "https://api.open-meteo.com/v1/forecast" + `?latitude=${w.lat}&longitude=${w.lon}${units}` + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,wind_direction_10m,is_day" + "&hourly=temperature_2m,precipitation_probability,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset" + "&timezone=auto&forecast_days=7&forecast_hours=24";
        fetcher.command = ["curl", "-sf", "--max-time", "15", url];
        fetcher.running = true;
    }

    // Géocodage Open-Meteo, sans clé ; coordonnées arrondies à la ville (2 décimales)
    function search(name: string): void {
        const q = name.trim();
        if (q.length < 2) {
            places = [];
            return;
        }
        geocoder.command = ["curl", "-sfG", "--max-time", "10", "https://geocoding-api.open-meteo.com/v1/search", "--data-urlencode", `name=${q}`, "-d", "count=6", "-d", "language=fr", "-d", "format=json"];
        geocoder.running = true;
    }

    function setPlace(p: var): void {
        Config.state.weatherLat = p.lat;
        Config.state.weatherLon = p.lon;
        Config.state.weatherLabel = p.label;
        places = [];
    }

    function clearPlace(): void {
        Config.state.weatherLabel = "";
        data = null;
        cache.setText("");
    }

    // Ville ou unités changées : nouvelle requête, après celle en cours s'il y en a une
    property bool stale: false
    onQueryChanged: {
        if (query === "")
            return;
        if (fetcher.running)
            stale = true;
        else
            refresh();
    }

    Process {
        id: geocoder

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.places = (JSON.parse(text).results ?? []).map(r => ({
                                label: r.name,
                                detail: [r.admin1, r.country].filter(x => x && x !== r.name).join(", "),
                                lat: Math.round(r.latitude * 100) / 100,
                                lon: Math.round(r.longitude * 100) / 100
                            }));
                } catch (e) {
                    root.places = [];
                }
            }
        }
    }

    Timer {
        running: root.enabled
        repeat: true
        triggeredOnStart: true
        interval: 30 * 60 * 1000
        onTriggered: root.refresh()
    }

    Process {
        id: fetcher

        onExited: {
            if (root.stale) {
                root.stale = false;
                root.refresh();
            }
        }

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (d.current && !root.stale) {
                        root.data = d;
                        root.updated = TimeFormat.time(new Date(), false);
                        cache.setText(text);
                    }
                } catch (e) {
                    // Réseau absent ou réponse invalide : on garde les données en cache
                }
            }
        }
    }

    FileView {
        id: cache

        path: Quickshell.cachePath("weather.json")
        printErrors: false
        onLoaded: {
            if (root.data === null) {
                try {
                    root.data = JSON.parse(text());
                } catch (e) {}
            }
        }
    }
}
