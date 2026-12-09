pragma Singleton

import QtQuick
import Quickshell

// Jour ou nuit d'après le lever et le coucher du soleil du jour (Open-Meteo, service
// Weather), sinon 7 h – 20 h. Sert à la veilleuse et au mode clair / sombre automatiques.
Singleton {
    id: root

    // Date du jour : change à minuit, pour que lever et coucher soient toujours ceux
    // d'aujourd'hui (même sans météo, ou avant sa prochaine mise à jour)
    property string day: new Date().toDateString()

    // Heures « 2026-11-03T07:58 » d'Open-Meteo (timezone=auto) : dans le fuseau de la ville
    // météo, décalage donné par utc_offset_seconds
    readonly property var offset: Weather.data?.utc_offset_seconds
    readonly property var sunrise: parse(Weather.data?.daily?.sunrise?.[0], 7, day, offset)
    readonly property var sunset: parse(Weather.data?.daily?.sunset?.[0], 20, day, offset)
    readonly property bool fromWeather: Weather.data?.daily?.sunset?.[0] !== undefined
    property bool night: compute()

    // Heure du jour (aujourd'hui) d'Open-Meteo, ou heure par défaut. Avec le décalage de la
    // ville, l'heure est ramenée au fuseau du système (ville météo dans un autre fuseau)
    function parse(iso: var, fallbackHour: int, dayKey: string, utcOffset: var): var {
        const today = new Date();
        const m0 = typeof iso === "string" ? /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(iso) : null;
        const d = m0 && typeof utcOffset === "number" ? new Date(Date.UTC(+m0[1], +m0[2] - 1, +m0[3], +m0[4], +m0[5]) - utcOffset * 1000) : typeof iso === "string" ? new Date(iso) : null;
        const h = d && !isNaN(d) ? d.getHours() : fallbackHour;
        const m = d && !isNaN(d) ? d.getMinutes() : 0;
        return new Date(today.getFullYear(), today.getMonth(), today.getDate(), h, m);
    }

    function compute(): bool {
        const now = new Date();
        return now < sunrise || now >= sunset;
    }

    // Avancement de la nuit, de 0 (jour) à 1 (nuit). Le soir, fondu de `fadeMin`
    // minutes centré sur le coucher ; le matin, deux fois plus court, centré sur le
    // lever. Sans fondu : 0 ou 1, comme `night`.
    function factor(fadeMin: real): real {
        if (!(fadeMin > 0))
            return compute() ? 1 : 0;
        const now = Date.now();
        const clamp = v => Math.max(0, Math.min(1, v));
        const eve = fadeMin * 60000, morn = eve / 2;
        const evening = clamp((now - (sunset.getTime() - eve / 2)) / eve);
        const morning = clamp((sunrise.getTime() + morn / 2 - now) / morn);
        return Math.max(evening, morning);
    }

    function format(d: var): string {
        return Qt.formatTime(d, "HH:mm");
    }

    onSunriseChanged: night = compute()
    onSunsetChanged: night = compute()

    Timer {
        running: true
        repeat: true
        interval: 60000
        onTriggered: {
            root.day = new Date().toDateString();
            root.night = root.compute();
        }
    }
}
