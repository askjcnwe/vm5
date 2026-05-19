/**
 * Visualization/Plotter.hx
 * Модуль построения графиков через HTML5 Canvas (JavaScript target).
 *
 * Реализует геометрическую интерпретацию интерполяции ..., (xn,yn)"
 *
 * Отрисовывает:
 * 1. Исходную функцию f(x) — если задана (зелёный)
 * 2. Интерполяционный многочлен P(x) — красный пунктир
 * 3. Узлы интерполяции (x_i, y_i) — синие точки
 * 4. Точку интерполяции x* — оранжевая точка
 * 5. Сетку и подписи осей
 *
 * Компилируется ТОЛЬКО для JS-таргета (использует js.html.*)
 */

#if js
import js.html.CanvasElement;
import js.html.CanvasRenderingContext2D;
import DataLoader;
import Lagrange;
import Newton;
import DifferenceTable;

typedef PlotConfig = {
    var canvas: CanvasElement;
    var points: Array<DataPoint>;
    var xTest: Float;
    ?var exactFn: Float -> Float;
    ?var title: String;
    ?var showGrid: Bool;
    ?var showNewton: Bool;
}

typedef ColorScheme = {
    var bg: String;
    var grid: String;
    var axis: String;
    var label: String;
    var exact: String;
    var lagrange: String;
    var newton: String;
    var nodes: String;
    var xtest: String;
}

class Plotter {

    static var LIGHT: ColorScheme = {
        bg: "#f8f9fa", grid: "#e9ecef", axis: "#adb5bd", label: "#6c757d",
        exact: "#2ec4b6", lagrange: "#e63946", newton: "#9b5de5",
        nodes: "#3a86ff", xtest: "#ff9f1c"
    };

    static var DARK: ColorScheme = {
        bg: "#0f0f1a", grid: "#1e1e3a", axis: "#4a4a6a", label: "#7a7a9a",
        exact: "#2ec4b6", lagrange: "#e63946", newton: "#9b5de5",
        nodes: "#3a86ff", xtest: "#ff9f1c"
    };

    /**
     * Основная функция отрисовки графика.
     * Принимает конфигурацию и рисует всё на переданном canvas.
     */
    public static function draw(cfg: PlotConfig) {
        var canvas = cfg.canvas;
        var ctx = canvas.getContext2d();
        var W = canvas.clientWidth > 0 ? canvas.clientWidth : canvas.width;
        var H = canvas.clientHeight > 0 ? canvas.clientHeight : canvas.height;

        // Поддержка Retina-дисплеев
        var dpr = js.Browser.window.devicePixelRatio > 0 ? js.Browser.window.devicePixelRatio : 1.0;
        canvas.width  = Std.int(W * dpr);
        canvas.height = Std.int(H * dpr);
        ctx.scale(dpr, dpr);

        // Определяем цветовую схему
        var isDark = js.Browser.window.matchMedia("(prefers-color-scheme: dark)").matches;
        var c = isDark ? DARK : LIGHT;

        var pad = { top: 30, right: 20, bottom: 35, left: 50 };

        var points = cfg.points;
        if (points == null || points.length == 0) return;

        // ── Диапазон данных ──────────────────────────────────────────
        var xMin = points[0].x;
        var xMax = points[points.length - 1].x;
        var yVals = points.map(p -> p.y);
        var yMin = Lambda.fold(yVals, Math.min, yVals[0]);
        var yMax = Lambda.fold(yVals, Math.max, yVals[0]);

        // Расширяем диапазон чуть-чуть, чтобы точки не лежали на краю
        if (cfg.exactFn != null) {
            var steps = 50;
            for (i in 0...(steps + 1)) {
                var x = xMin + i * (xMax - xMin) / steps;
                var y = cfg.exactFn(x);
                if (Math.isFinite(y)) { yMin = Math.min(yMin, y); yMax = Math.max(yMax, y); }
            }
        }
        var yPad = (yMax - yMin) * 0.12;
        yMin -= yPad; yMax += yPad;
        if (Math.abs(yMax - yMin) < 1e-10) { yMin -= 1; yMax += 1; }

        // ── Функции преобразования координат ────────────────────────
        var plotW = W - pad.left - pad.right;
        var plotH = H - pad.top  - pad.bottom;
        var tx = function(x: Float): Float return pad.left + (x - xMin) / (xMax - xMin) * plotW;
        var ty = function(y: Float): Float return H - pad.bottom - (y - yMin) / (yMax - yMin) * plotH;

        // ── Фон ──────────────────────────────────────────────────────
        ctx.fillStyle = c.bg;
        ctx.fillRect(0, 0, W, H);

        // ── Сетка ────────────────────────────────────────────────────
        if (cfg.showGrid != false) {
            ctx.strokeStyle = c.grid;
            ctx.lineWidth = 0.5;
            var gx = 6; var gy = 5;
            for (i in 0...(gx + 1)) {
                var x = xMin + i * (xMax - xMin) / gx;
                ctx.beginPath(); ctx.moveTo(tx(x), pad.top); ctx.lineTo(tx(x), H - pad.bottom); ctx.stroke();
            }
            for (i in 0...(gy + 1)) {
                var y = yMin + i * (yMax - yMin) / gy;
                ctx.beginPath(); ctx.moveTo(pad.left, ty(y)); ctx.lineTo(W - pad.right, ty(y)); ctx.stroke();
            }
        }

        // ── Оси ──────────────────────────────────────────────────────
        ctx.strokeStyle = c.axis;
        ctx.lineWidth = 1.0;
        // Ось X (если y=0 в пределах диапазона)
        if (yMin <= 0 && yMax >= 0) {
            ctx.beginPath(); ctx.moveTo(pad.left, ty(0)); ctx.lineTo(W - pad.right, ty(0)); ctx.stroke();
        }
        // Ось Y (если x=0 в пределах диапазона)
        if (xMin <= 0 && xMax >= 0) {
            ctx.beginPath(); ctx.moveTo(tx(0), pad.top); ctx.lineTo(tx(0), H - pad.bottom); ctx.stroke();
        }
        // Рамка области
        ctx.beginPath();
        ctx.rect(pad.left, pad.top, plotW, plotH);
        ctx.stroke();

        // ── Подписи осей ─────────────────────────────────────────────
        ctx.fillStyle = c.label;
        ctx.font = "9px monospace";
        ctx.textAlign = "center";
        var nXLabels = Math.min(6, points.length + 1);
        for (i in 0...nXLabels) {
            var x = xMin + i * (xMax - xMin) / (nXLabels - 1);
            ctx.fillText(DifferenceTable.fmt(x).substr(0, 6), tx(x), H - pad.bottom + 12);
        }
        ctx.textAlign = "right";
        var nYLabels = 5;
        for (i in 0...nYLabels) {
            var y = yMin + i * (yMax - yMin) / (nYLabels - 1);
            ctx.fillText(DifferenceTable.fmt(y).substr(0, 6), pad.left - 4, ty(y) + 3);
        }

        // ── Заголовок ────────────────────────────────────────────────
        if (cfg.title != null && cfg.title != "") {
            ctx.fillStyle = c.label;
            ctx.font = "10px monospace";
            ctx.textAlign = "center";
            ctx.fillText(cfg.title, W / 2, pad.top - 8);
        }

        // ── Линия: точная функция f(x) ───────────────────────────────
        if (cfg.exactFn != null) {
            ctx.strokeStyle = c.exact;
            ctx.lineWidth = 2.0;
            ctx.setLineDash([]);
            ctx.beginPath();
            var steps = 300;
            var started = false;
            for (i in 0...(steps + 1)) {
                var x = xMin + i * (xMax - xMin) / steps;
                var y = cfg.exactFn(x);
                if (!Math.isFinite(y) || Math.abs(y) > 1e8) { started = false; continue; }
                var cx = tx(x); var cy = ty(y);
                if (!started) { ctx.moveTo(cx, cy); started = true; }
                else ctx.lineTo(cx, cy);
            }
            ctx.stroke();
        }

        // ── Линия: полином Лагранжа ───────────────────────────────────
        ctx.strokeStyle = c.lagrange;
        ctx.lineWidth = 1.8;
        ctx.setLineDash([6.0, 3.0]);
        ctx.beginPath();
        var started2 = false;
        var steps2 = 300;
        for (i in 0...(steps2 + 1)) {
            var x = xMin + i * (xMax - xMin) / steps2;
            try {
                var y = Lagrange.interpolate(points, x);
                if (!Math.isFinite(y) || Math.abs(y) > 1e8) { started2 = false; continue; }
                var cx = tx(x); var cy = ty(y);
                if (!started2) { ctx.moveTo(cx, cy); started2 = true; }
                else ctx.lineTo(cx, cy);
            } catch (_: Dynamic) { started2 = false; }
        }
        ctx.stroke();
        ctx.setLineDash([]);

        // ── Линия: полином Ньютона (разд. разности, вперёд) ──────────
        if (cfg.showNewton == true) {
            var dd = DifferenceTable.dividedDifferences(points);
            ctx.strokeStyle = c.newton;
            ctx.lineWidth = 1.5;
            ctx.setLineDash([3.0, 4.0]);
            ctx.beginPath();
            var startedN = false;
            for (i in 0...(steps2 + 1)) {
                var x = xMin + i * (xMax - xMin) / steps2;
                try {
                    var y = Newton.dividedForward(points, dd, x);
                    if (!Math.isFinite(y) || Math.abs(y) > 1e8) { startedN = false; continue; }
                    var cx = tx(x); var cy = ty(y);
                    if (!startedN) { ctx.moveTo(cx, cy); startedN = true; }
                    else ctx.lineTo(cx, cy);
                } catch (_: Dynamic) { startedN = false; }
            }
            ctx.stroke();
            ctx.setLineDash([]);
        }

        // ── Узлы интерполяции (x_i, y_i) ────────────────────────────
        ctx.fillStyle = c.nodes;
        ctx.strokeStyle = isDark ? "#1a1a3e" : "#ffffff";
        ctx.lineWidth = 1.5;
        for (p in points) {
            var cx = tx(p.x); var cy = ty(p.y);
            ctx.beginPath();
            ctx.arc(cx, cy, 4.5, 0, Math.PI * 2);
            ctx.fill();
            ctx.stroke();
        }

        // ── Вертикальная пунктирная линия от x* ─────────────────────
        if (Math.isFinite(cfg.xTest) && cfg.xTest >= xMin && cfg.xTest <= xMax) {
            ctx.strokeStyle = c.xtest;
            ctx.lineWidth = 1.0;
            ctx.setLineDash([3.0, 3.0]);
            ctx.globalAlpha = 0.5;
            ctx.beginPath();
            ctx.moveTo(tx(cfg.xTest), H - pad.bottom);
            ctx.lineTo(tx(cfg.xTest), pad.top);
            ctx.stroke();
            ctx.setLineDash([]);
            ctx.globalAlpha = 1.0;

            // Точка интерполяции на полиноме
            try {
                var y0 = Lagrange.interpolate(points, cfg.xTest);
                if (Math.isFinite(y0) && Math.abs(y0) < 1e8) {
                    ctx.fillStyle = c.xtest;
                    ctx.strokeStyle = isDark ? "#333" : "#fff";
                    ctx.lineWidth = 2.0;
                    ctx.beginPath();
                    ctx.arc(tx(cfg.xTest), ty(y0), 6, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.stroke();

                    // Подпись значения
                    ctx.fillStyle = c.xtest;
                    ctx.font = "9px monospace";
                    ctx.textAlign = "left";
                    var labelX = tx(cfg.xTest) + 8;
                    var labelY = ty(y0) - 6;
                    if (labelX > W - 80) labelX = tx(cfg.xTest) - 80;
                    ctx.fillText(
                        '(${DifferenceTable.fmt(cfg.xTest)}, ${DifferenceTable.fmt(y0)})',
                        labelX, labelY
                    );
                }
            } catch (_: Dynamic) {}
        }

        // ── Легенда ───────────────────────────────────────────────────
        drawLegend(ctx, W, pad.top + 8, c, cfg.exactFn != null, cfg.showNewton == true);
    }

    static function drawLegend(
        ctx: CanvasRenderingContext2D, W: Float, y: Float,
        c: ColorScheme, hasExact: Bool, hasNewton: Bool
    ) {
        var items: Array<{ color: String, dash: Array<Float>, label: String }> = [
            { color: c.nodes,   dash: [],     label: "Узлы (x_i, y_i)" },
            { color: c.lagrange, dash: [5.0,2.0], label: "Лагранж L_n(x)" },
        ];
        if (hasExact) items.push({ color: c.exact, dash: [], label: "f(x) точная" });
        if (hasNewton) items.push({ color: c.newton, dash: [2.0,3.0], label: "Ньютон N_n(x)" });
        items.push({ color: c.xtest, dash: [], label: "x* (точка интерп.)" });

        var lx = W - 8.0;
        ctx.font = "9px monospace";
        ctx.textAlign = "right";

        for (item in items) {
            // Цветная линия/точка
            ctx.strokeStyle = item.color;
            ctx.fillStyle  = item.color;
            ctx.lineWidth = 1.5;
            if (item.dash.length > 0) {
                ctx.setLineDash(item.dash);
                ctx.beginPath(); ctx.moveTo(lx - 90, y + 3); ctx.lineTo(lx - 76, y + 3); ctx.stroke();
                ctx.setLineDash([]);
            } else {
                ctx.beginPath(); ctx.arc(lx - 83, y + 3, 3, 0, Math.PI * 2); ctx.fill();
            }
            // Текст
            ctx.fillStyle = c.label;
            ctx.fillText(item.label, lx, y + 6);
            y += 14;
        }
    }

    /**
     * Нарисовать сравнительный график погрешностей методов.
     * Ось X: точки проверки от x_0 до x_n.
     * Ось Y: |f(x) - P(x)| — погрешность каждого метода.
     */
    public static function drawErrors(
        canvas: CanvasElement,
        points: Array<DataPoint>,
        exactFn: Float -> Float
    ) {
        var ctx = canvas.getContext2d();
        var W = canvas.clientWidth > 0 ? canvas.clientWidth : canvas.width;
        var H = 160;
        canvas.width = W; canvas.height = H;

        var isDark = js.Browser.window.matchMedia("(prefers-color-scheme: dark)").matches;
        var c = isDark ? DARK : LIGHT;

        ctx.fillStyle = c.bg; ctx.fillRect(0, 0, W, H);

        var sorted = DataLoader.sortByX(points);
        var xMin = sorted[0].x; var xMax = sorted[sorted.length - 1].x;
        var dd = DifferenceTable.dividedDifferences(sorted);

        var nSteps = 100;
        var errors: Array<{ x: Float, lagr: Float, newt: Float }> = [];

        for (i in 1...(nSteps)) {
            var x = xMin + i * (xMax - xMin) / nSteps;
            try {
                var exact = exactFn(x);
                var lagr  = Math.abs(Lagrange.interpolate(sorted, x) - exact);
                var newt  = Math.abs(Newton.dividedForward(sorted, dd, x) - exact);
                errors.push({ x: x, lagr: lagr, newt: newt });
            } catch (_: Dynamic) {}
        }

        if (errors.length == 0) return;

        var maxErr = Lambda.fold(errors, function(e, m) return Math.max(m, Math.max(e.lagr, e.newt)), 0.0);
        if (maxErr < 1e-15) maxErr = 1e-10;

        var pad = { top: 20, right: 10, bottom: 20, left: 60 };
        var plotW = W - pad.left - pad.right;
        var plotH = H - pad.top - pad.bottom;
        var tx = function(x: Float) return pad.left + (x - xMin) / (xMax - xMin) * plotW;
        var ty = function(y: Float) return H - pad.bottom - (y / maxErr) * plotH;

        ctx.fillStyle = c.label; ctx.font = "9px monospace"; ctx.textAlign = "center";
        ctx.fillText("Погрешности методов", W / 2, 12);

        // Лагранж
        ctx.strokeStyle = c.lagrange; ctx.lineWidth = 1.5; ctx.beginPath();
        for (i in 0...errors.length) {
            var e = errors[i];
            var px = tx(e.x); var py = ty(e.lagr);
            i == 0 ? ctx.moveTo(px, py) : ctx.lineTo(px, py);
        }
        ctx.stroke();

        // Ньютон
        ctx.strokeStyle = c.newton; ctx.lineWidth = 1.5; ctx.setLineDash([4.0,2.0]);
        ctx.beginPath();
        for (i in 0...errors.length) {
            var e = errors[i];
            i == 0 ? ctx.moveTo(tx(e.x), ty(e.newt)) : ctx.lineTo(tx(e.x), ty(e.newt));
        }
        ctx.stroke(); ctx.setLineDash([]);

        // Подписи Y
        ctx.fillStyle = c.label; ctx.textAlign = "right";
        ctx.fillText(DifferenceTable.fmt(maxErr).substr(0, 8), pad.left - 4, pad.top + 4);
        ctx.fillText("0", pad.left - 4, H - pad.bottom + 4);
    }
}
#end
