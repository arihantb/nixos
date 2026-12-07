pragma Singleton

import QtQuick
import Quickshell

// Launcher answers worked out on the spot, without the network:
//   2+2*3   sqrt(2)*pi   15% of 80   5!   2^10
//   10 km to mi   180 cm in ft   30 c to f   2 gb to mb   90 kmh in mph
//   in 100 days   days until 25 dec   days since 2024-01-01
// `answer(query)` returns { text, copy, hint, icon } or null.
Singleton {
    id: root

    function answer(query) {
        const q = query.trim().toLowerCase();
        if (!q)
            return null;
        return unit(q) ?? date(q) ?? math(q);
    }

    // ---- Maths ----

    readonly property var consts: ({ pi: Math.PI, "π": Math.PI, e: Math.E, tau: 2 * Math.PI, phi: (1 + Math.sqrt(5)) / 2 })
    readonly property var funcs: ({
            sqrt: Math.sqrt, cbrt: Math.cbrt, abs: Math.abs, exp: Math.exp,
            ln: Math.log, log: Math.log10, log2: Math.log2,
            sin: Math.sin, cos: Math.cos, tan: Math.tan,
            asin: Math.asin, acos: Math.acos, atan: Math.atan,
            round: Math.round, floor: Math.floor, ceil: Math.ceil,
            min: Math.min, max: Math.max, pow: Math.pow
        })

    function math(q) {
        let src = q.replace(/^=/, "").replace(/×/g, "*").replace(/÷/g, "/").replace(/\*\*/g, "^").replace(/\s+/g, "");
        // "15% of 80"
        const pct = src.match(/^([\d.]+)%of([\d.]+)$/);
        if (pct)
            return result(Number(pct[1]) * Number(pct[2]) / 100, q);
        // Something to work out: a digit or constant, and an operator or function.
        if (!/[\d)π]|pi|tau|phi|\be\b/.test(src) || !/[-+*/^%!(]/.test(src))
            return null;
        if (/^[\d.]+$/.test(src) || /^-?[\d.]+$/.test(src))
            return null;
        let v;
        try {
            v = evaluate(src);
        } catch (e) {
            return null;
        }
        return typeof v === "number" && isFinite(v) ? result(v, q) : null;
    }

    function result(v, q) {
        const t = format(v);
        return { text: t, copy: String(Math.round(v * 1e10) / 1e10), hint: q.replace(/^=/, "") + " =", icon: "calculate" };
    }

    // Recursive descent: + - over * / % over unary over ^ over postfix ! over atoms.
    function evaluate(src) {
        let i = 0;
        const peek = () => src[i];
        const eat = c => {
            if (src[i] === c) {
                i++;
                return true;
            }
            return false;
        };
        function expr() {
            let v = term();
            for (;;) {
                if (eat("+"))
                    v += term();
                else if (eat("-"))
                    v -= term();
                else
                    return v;
            }
        }
        function term() {
            let v = unary();
            for (;;) {
                if (eat("*"))
                    v *= unary();
                else if (eat("/"))
                    v /= unary();
                else if (peek() === "%" && !/[\d(a-zπ.]/.test(src[i + 1] ?? "")) {
                    // A trailing percent: "50%" is 0.5
                    i++;
                    v /= 100;
                } else if (eat("%"))
                    v %= unary();
                else if (/[(a-zπ]/.test(peek() ?? ""))
                    // Implicit multiplication: 2pi, 3(4+1)
                    v *= unary();
                else
                    return v;
            }
        }
        function unary() {
            if (eat("-"))
                return -unary();
            if (eat("+"))
                return unary();
            return power();
        }
        function power() {
            const b = postfix();
            if (eat("^"))
                return Math.pow(b, unary());
            return b;
        }
        function postfix() {
            let v = atom();
            while (eat("!"))
                v = factorial(v);
            return v;
        }
        function atom() {
            if (eat("(")) {
                const v = expr();
                eat(")");
                return v;
            }
            const num = src.slice(i).match(/^(\d+\.?\d*|\.\d+)(e[-+]?\d+)?/);
            if (num) {
                i += num[0].length;
                return Number(num[0]);
            }
            const word = src.slice(i).match(/^[a-zπ][a-z0-9]*/);
            if (word) {
                i += word[0].length;
                if (root.funcs[word[0]]) {
                    if (!eat("("))
                        throw "call";
                    const args = [expr()];
                    while (eat(","))
                        args.push(expr());
                    eat(")");
                    return root.funcs[word[0]](...args);
                }
                if (word[0] in root.consts)
                    return root.consts[word[0]];
            }
            throw "token";
        }
        const v = expr();
        if (i !== src.length)
            throw "trailing";
        return v;
    }

    function factorial(n) {
        if (n < 0 || n > 170 || n !== Math.floor(n))
            return NaN;
        let r = 1;
        for (let k = 2; k <= n; k++)
            r *= k;
        return r;
    }

    function format(v) {
        if (Math.abs(v) >= 1e15 || (Math.abs(v) < 1e-6 && v !== 0))
            return v.toExponential(6).replace(/\.?0+e/, "e");
        const r = Math.round(v * 1e10) / 1e10;
        return r.toLocaleString(Qt.locale("en_US"), "f", decimals(r)).replace(/,/g, " ");
    }

    function decimals(v) {
        const s = String(v);
        return s.includes(".") ? Math.min(10, s.split(".")[1].length) : 0;
    }

    // ---- Units ----

    // name -> [dimension, factor to the base unit, shown as]
    readonly property var units: {
        const u = {};
        const add = (dim, f, shown, ...names) => names.forEach(n => u[n] = [dim, f, shown]);
        add("len", 0.001, "mm", "mm", "millimeter", "millimeters", "millimetre", "millimetres");
        add("len", 0.01, "cm", "cm", "centimeter", "centimeters", "centimetre", "centimetres");
        add("len", 1, "m", "m", "meter", "meters", "metre", "metres");
        add("len", 1000, "km", "km", "kilometer", "kilometers", "kilometre", "kilometres");
        add("len", 0.0254, "in", "in", "inch", "inches", "\"");
        add("len", 0.3048, "ft", "ft", "foot", "feet", "'");
        add("len", 0.9144, "yd", "yd", "yard", "yards");
        add("len", 1609.344, "mi", "mi", "mile", "miles");
        add("len", 1852, "nmi", "nmi");
        add("mass", 1e-6, "mg", "mg");
        add("mass", 0.001, "g", "g", "gram", "grams");
        add("mass", 1, "kg", "kg", "kilo", "kilos", "kilogram", "kilograms");
        add("mass", 1000, "t", "t", "tonne", "tonnes", "ton", "tons");
        add("mass", 0.0283495, "oz", "oz", "ounce", "ounces");
        add("mass", 0.453592, "lb", "lb", "lbs", "pound", "pounds");
        add("mass", 6.35029, "st", "st", "stone");
        add("vol", 0.001, "ml", "ml");
        add("vol", 1, "l", "l", "liter", "liters", "litre", "litres");
        add("vol", 0.00492892, "tsp", "tsp");
        add("vol", 0.0147868, "tbsp", "tbsp");
        add("vol", 0.236588, "cup", "cup", "cups");
        add("vol", 0.0295735, "fl oz", "floz");
        add("vol", 0.473176, "pt", "pt", "pint", "pints");
        add("vol", 3.78541, "gal", "gal", "gallon", "gallons");
        add("area", 1, "m²", "m2", "m²", "sqm");
        add("area", 1e6, "km²", "km2", "km²");
        add("area", 1e4, "ha", "ha", "hectare", "hectares");
        add("area", 4046.86, "acre", "acre", "acres");
        add("area", 0.092903, "ft²", "ft2", "sqft", "ft²");
        add("speed", 1, "m/s", "m/s", "mps");
        add("speed", 1 / 3.6, "km/h", "km/h", "kmh", "kph");
        add("speed", 0.44704, "mph", "mph");
        add("speed", 0.514444, "kn", "kn", "knot", "knots");
        add("data", 0.125, "bit", "bit", "bits");
        add("data", 1, "B", "b", "byte", "bytes");
        add("data", 1e3, "KB", "kb");
        add("data", 1e6, "MB", "mb");
        add("data", 1e9, "GB", "gb");
        add("data", 1e12, "TB", "tb");
        add("data", 1024, "KiB", "kib");
        add("data", 1048576, "MiB", "mib");
        add("data", 1073741824, "GiB", "gib");
        add("data", 1099511627776, "TiB", "tib");
        add("time", 1, "s", "s", "sec", "secs", "second", "seconds");
        add("time", 60, "min", "min", "mins", "minute", "minutes");
        add("time", 3600, "h", "h", "hr", "hrs", "hour", "hours");
        add("time", 86400, "d", "d", "day", "days");
        add("time", 604800, "wk", "wk", "week", "weeks");
        add("time", 31557600, "yr", "yr", "year", "years");
        add("energy", 1, "J", "j", "joule", "joules");
        add("energy", 4184, "kcal", "kcal", "calories");
        add("energy", 3.6e6, "kWh", "kwh");
        return u;
    }
    readonly property var temps: ({ c: "C", "°c": "C", celsius: "C", f: "F", "°f": "F", fahrenheit: "F", k: "K", kelvin: "K" })

    function unit(q) {
        const m = q.match(/^(-?[\d.,]+)\s*([a-z°²"'/]+(?:\s?oz)?)\s+(?:to|in|as|into|=)\s+([a-z°²"'/]+(?:\s?oz)?)$/);
        if (!m)
            return null;
        const v = Number(m[1].replace(/,/g, ""));
        const from = m[2].replace(/\s/g, ""), to = m[3].replace(/\s/g, "");
        if (isNaN(v))
            return null;
        if (temps[from] && temps[to]) {
            const k = temps[from] === "C" ? v + 273.15 : temps[from] === "F" ? (v - 32) * 5 / 9 + 273.15 : v;
            const out = temps[to] === "C" ? k - 273.15 : temps[to] === "F" ? (k - 273.15) * 9 / 5 + 32 : k;
            const t = format(Math.round(out * 100) / 100) + " °" + temps[to];
            return { text: t, copy: t, hint: `${format(v)} °${temps[from]}`, icon: "thermostat" };
        }
        const a = units[from], b = units[to];
        if (!a || !b || a[0] !== b[0])
            return null;
        const out = v * a[1] / b[1];
        const t = format(Number(out.toPrecision(8))) + " " + b[2];
        return { text: t, copy: format(Number(out.toPrecision(8))), hint: `${format(v)} ${a[2]}`, icon: "straighten" };
    }

    // ---- Dates ----

    readonly property var monthNames: ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    function parseDate(s) {
        s = s.trim();
        let m = s.match(/^(\d{4})-(\d{1,2})-(\d{1,2})$/);
        if (m)
            return new Date(+m[1], +m[2] - 1, +m[3]);
        m = s.match(/^(\d{1,2})\s+([a-z]{3})[a-z]*\.?(?:\s+(\d{4}))?$/) ?? s.match(/^([a-z]{3})[a-z]*\s+(\d{1,2})(?:,?\s+(\d{4}))?$/);
        if (!m)
            return null;
        const [day, mon] = /^\d/.test(m[1]) ? [+m[1], m[2]] : [+m[2], m[1]];
        const mi = monthNames.indexOf(mon);
        if (mi < 0)
            return null;
        const now = new Date();
        let d = new Date(m[3] ? +m[3] : now.getFullYear(), mi, day);
        return d;
    }

    function date(q) {
        const today = new Date();
        today.setHours(0, 0, 0, 0);
        const fmt = d => d.toLocaleDateString(Qt.locale("en_GB"), "dddd, d MMMM yyyy");
        // in 100 days / 3 weeks from now / 10 days ago
        let m = q.match(/^(?:in\s+)?(\d+)\s+(day|days|week|weeks|month|months|year|years)(\s+from now|\s+ago)?$/);
        if (m && (q.startsWith("in ") || m[3])) {
            const n = +m[1] * (m[3]?.includes("ago") ? -1 : 1);
            const d = new Date(today);
            if (m[2].startsWith("day"))
                d.setDate(d.getDate() + n);
            else if (m[2].startsWith("week"))
                d.setDate(d.getDate() + 7 * n);
            else if (m[2].startsWith("month"))
                d.setMonth(d.getMonth() + n);
            else
                d.setFullYear(d.getFullYear() + n);
            return { text: fmt(d), copy: Qt.formatDate(d, "yyyy-MM-dd"), hint: q, icon: "event" };
        }
        // days until 25 dec / days since 2024-01-01
        m = q.match(/^(?:days?|weeks?)\s+(until|till|to|since|from)\s+(.+)$/);
        if (m) {
            let d = parseDate(m[2]);
            if (!d)
                return null;
            const future = /until|till|to/.test(m[1]);
            if (future && d < today && !/\d{4}/.test(m[2]))
                d.setFullYear(d.getFullYear() + 1);
            const days = Math.round(Math.abs(d - today) / 86400000);
            const weeks = Math.floor(days / 7);
            const t = days + (days === 1 ? " day" : " days");
            return { text: t, copy: String(days), hint: `${future ? "until" : "since"} ${fmt(d)}${weeks ? "  ·  " + weeks + " weeks " + days % 7 + " days" : ""}`, icon: "date_range" };
        }
        return null;
    }
}
