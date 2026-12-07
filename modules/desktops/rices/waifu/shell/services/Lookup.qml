pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Launcher answers that wait on a process or the network:
//   time tokyo   time in new york          (the system's time zone list)
//   100 usd   100 usd to eur   5k jpy in inr   (open.er-api.com, cached 6 h)
//   weather   weather lisbon               (wttr.in)
// `request(query)` starts one; `answer` fills in for `query` when it arrives.
Singleton {
    id: root

    property string query: ""
    property var answer: null
    property var zones: []
    property var rates: null
    property real ratesAt: 0
    property var pending: null

    // Short names and cities whose zone is named after another city.
    readonly property var cities: ({
            "nyc": "America/New_York", "ny": "America/New_York", "new york": "America/New_York", "boston": "America/New_York",
            "washington": "America/New_York", "miami": "America/New_York", "la": "America/Los_Angeles",
            "san francisco": "America/Los_Angeles", "sf": "America/Los_Angeles", "seattle": "America/Los_Angeles",
            "silicon valley": "America/Los_Angeles", "austin": "America/Chicago", "dallas": "America/Chicago",
            "houston": "America/Chicago", "delhi": "Asia/Kolkata", "new delhi": "Asia/Kolkata", "mumbai": "Asia/Kolkata",
            "bangalore": "Asia/Kolkata", "bengaluru": "Asia/Kolkata", "chennai": "Asia/Kolkata", "pune": "Asia/Kolkata",
            "hyderabad": "Asia/Kolkata", "india": "Asia/Kolkata", "ist": "Asia/Kolkata", "beijing": "Asia/Shanghai",
            "china": "Asia/Shanghai", "japan": "Asia/Tokyo", "osaka": "Asia/Tokyo", "kyoto": "Asia/Tokyo",
            "korea": "Asia/Seoul", "uk": "Europe/London", "england": "Europe/London", "germany": "Europe/Berlin",
            "munich": "Europe/Berlin", "france": "Europe/Paris", "spain": "Europe/Madrid", "barcelona": "Europe/Madrid",
            "italy": "Europe/Rome", "milan": "Europe/Rome", "dubai": "Asia/Dubai", "abu dhabi": "Asia/Dubai",
            "sydney": "Australia/Sydney", "australia": "Australia/Sydney", "toronto": "America/Toronto",
            "vancouver": "America/Vancouver", "utc": "UTC", "gmt": "UTC"
        })

    // Symbols and words for currency codes.
    readonly property var currencyWords: ({
            "$": "USD", "dollar": "USD", "dollars": "USD", "bucks": "USD", "€": "EUR", "euro": "EUR", "euros": "EUR",
            "£": "GBP", "pound": "GBP", "pounds": "GBP", "¥": "JPY", "yen": "JPY", "₹": "INR", "rupee": "INR", "rupees": "INR",
            "rs": "INR", "yuan": "CNY", "rmb": "CNY", "won": "KRW", "franc": "CHF", "francs": "CHF", "₽": "RUB", "rouble": "RUB",
            "ruble": "RUB", "lira": "TRY", "dirham": "AED", "dirhams": "AED", "real": "BRL", "reais": "BRL", "peso": "MXN", "pesos": "MXN"
        })

    readonly property string home: Settings.data.currencyBase || Qt.locale().currencySymbol(Locale.CurrencyIsoCode) || "USD"

    function request(q) {
        query = q;
        answer = null;
        if (q.trim())
            debounce.restart();
    }

    function done(q, a) {
        if (root.query === q)
            root.answer = a;
    }

    function run() {
        const q = query.trim();
        const lower = q.toLowerCase();
        let m = lower.match(/^(?:time|clock|what time is it)\s+(?:in\s+|at\s+)?(.+)$/);
        if (m)
            return clock(q, m[1].trim());
        m = lower.match(/^(?:weather|forecast)(?:\s+(?:in\s+)?(.+))?$/);
        if (m)
            return weather(q, m[1] ?? "");
        m = lower.match(/^([$€£¥₹₽]?)\s*([\d.,]+)\s*(k|m)?\s*([a-z$€£¥₹₽]+)?(?:\s+(?:to|in|into|as)\s+([a-z$€£¥₹₽]+))?$/);
        const isMoney = w => !w || w in currencyWords || /^[a-z]{3}$/.test(w);
        if (m && (m[1] || m[4]) && isMoney(m[4]) && isMoney(m[5]) && !(m[4] in Calc.units))
            return money(q, m);
    }

    // ---- Clock ----

    function clock(q, place) {
        if (!zones.length) {
            pending = () => clock(q, place);
            zoneList.running = true;
            return;
        }
        const key = place.replace(/\s+/g, "_");
        const zone = cities[place] ?? zones.find(z => z.toLowerCase() === key) ?? zones.find(z => z.toLowerCase().split("/").pop() === key) ?? zones.find(z => z.toLowerCase().split("/").pop().startsWith(key));
        if (!zone)
            return;
        offset.zone = zone;
        offset.q = q;
        offset.place = place;
        offset.running = true;
    }

    Process {
        id: zoneList

        command: ["timedatectl", "list-timezones"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.zones = text.trim().split("\n");
                const next = root.pending;
                root.pending = null;
                next?.();
            }
        }
    }

    Process {
        id: offset

        property string zone
        property string q
        property string place

        command: ["env", "TZ=" + zone, "date", "+%z"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/^([+-])(\d\d)(\d\d)$/);
                if (!m)
                    return;
                const mins = (m[1] === "-" ? -1 : 1) * (+m[2] * 60 + +m[3]);
                const now = new Date();
                // A date whose local fields read as that zone's wall clock.
                const there = new Date(now.getTime() + (mins + now.getTimezoneOffset()) * 60000);
                const diff = (mins + now.getTimezoneOffset()) / 60;
                const named = root.cities[offset.place] ? offset.place.replace(/\b\w/g, c => c.toUpperCase()) : offset.zone.split("/").pop().replace(/_/g, " ");
                const t = Qt.formatTime(there, "HH:mm");
                root.done(offset.q, {
                    text: t,
                    copy: t,
                    hint: `${named}  ·  ${Qt.formatDate(there, "ddd, d MMM")}  ·  UTC${m[1]}${+m[2]}${m[3] !== "00" ? ":" + m[3] : ""}  ·  ` + (diff === 0 ? "same as here" : `${diff > 0 ? "+" : ""}${diff} h from here`),
                    icon: "schedule"
                });
            }
        }
    }

    // ---- Money ----

    function code(word) {
        if (!word)
            return "";
        return currencyWords[word] ?? word.toUpperCase();
    }

    function money(q, m) {
        if (!rates || Date.now() - ratesAt > 6 * 3600 * 1000) {
            pending = () => money(q, m);
            fetchRates();
            return;
        }
        let amount = Number(m[2].replace(/,/g, ""));
        if (m[3] === "k")
            amount *= 1e3;
        else if (m[3] === "m")
            amount *= 1e6;
        const from = code(m[1] || m[4]);
        let to = code(m[5]) || (from === root.home ? "USD" : root.home);
        if (!rates[from] || !rates[to] || isNaN(amount))
            return;
        const out = amount / rates[from] * rates[to];
        const shown = out.toLocaleString(Qt.locale("en_US"), "f", out < 1 ? 4 : 2);
        done(q, {
            text: shown + " " + to,
            copy: out.toFixed(2),
            hint: `${amount.toLocaleString(Qt.locale("en_US"), "f", amount % 1 ? 2 : 0)} ${from}  ·  1 ${from} = ${(rates[to] / rates[from]).toPrecision(5)} ${to}`,
            icon: "currency_exchange"
        });
    }

    function fetchRates() {
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                const data = JSON.parse(xhr.responseText);
                if (data.rates) {
                    root.rates = data.rates;
                    root.ratesAt = Date.now();
                    const next = root.pending;
                    root.pending = null;
                    next?.();
                }
            } catch (e) {}
        };
        xhr.open("GET", "https://open.er-api.com/v6/latest/USD");
        xhr.send();
    }

    // ---- Weather ----

    function weather(q, place) {
        weatherProc.running = false;
        weatherProc.q = q;
        weatherProc.place = place;
        weatherProc.running = true;
    }

    // curl, not XMLHttpRequest: wttr.in answers browsers with a web page.
    Process {
        id: weatherProc

        property string q
        property string place

        command: ["curl", "-s", "--max-time", "8", "https://wttr.in/" + encodeURIComponent(place) + "?format=%c|%t|%C|%w|%l|%f"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("|");
                if (parts.length < 6 || text.includes("<"))
                    return;
                root.done(weatherProc.q, {
                    text: parts[1].replace(/^\+/, "") + "  " + parts[0].trim(),
                    copy: parts[1].replace(/^\+/, ""),
                    hint: `${parts[4] || weatherProc.place || "Here"}  ·  ${parts[2]}  ·  wind ${parts[3]}  ·  feels like ${parts[5].replace(/^\+/, "")}`,
                    icon: "partly_cloudy_day"
                });
            }
        }
    }

    Timer {
        id: debounce

        interval: 250
        onTriggered: root.run()
    }
}
