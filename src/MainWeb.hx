import js.Browser;
import js.html.CanvasElement;
import js.html.CanvasRenderingContext2D;
import DataLoader;
import DifferenceTable;
import Lagrange;
import Newton;
import Stirling;
import Bessel;

class MainWeb {

    static var canvas: CanvasElement;
    static var ctx: CanvasRenderingContext2D;
    static var outputEl: js.html.Element;
    static var currentPoints: Array<DataPoint> = null;
    static var currentFunc: Null<GeneratorFunction> = null;

    static function main() {
        if (Browser.window == null || Browser.document == null) return;
        Browser.window.onload = function() {
            canvas   = cast Browser.document.getElementById("plotCanvas");
            ctx      = canvas.getContext2d();
            outputEl = Browser.document.getElementById("output");
            setupHandlers();
            runDemo();
        };
    }

    static function setupHandlers() {
        var btnManual = Browser.document.getElementById("btnManual");
        if (btnManual != null) btnManual.onclick = function() { runManual(); };

        var btnGenerate = Browser.document.getElementById("btnGenerate");
        if (btnGenerate != null) btnGenerate.onclick = function() { runGenerate(); };

        var fileInput: js.html.InputElement = cast Browser.document.getElementById("fileInput");
        if (fileInput != null) {
            fileInput.onchange = function() {
                if (fileInput.files.length > 0) {
                    var reader = new js.html.FileReader();
                    reader.onload = function() {
                        try {
                            var pts = DataLoader.fromString(cast(reader.result, String));
                            runInterpolation(pts, null, null);
                        } catch (e: String) { showError(e); }
                    };
                    reader.readAsText(fileInput.files.item(0));
                }
            };
        }
    }

    // ── Демо по умолчанию ────────────────────────────────────────────
    static function runDemo() {
        var pts = DataLoader.fromArrays(
            [0.1, 0.2, 0.3, 0.4, 0.5],
            [1.25, 2.38, 3.79, 5.44, 7.14]
        );
        runInterpolation(pts, 0.35, null);
    }

    // ── Ручной ввод ──────────────────────────────────────────────────
    static function runManual() {
        var xEl: js.html.TextAreaElement = cast Browser.document.getElementById("xInput");
        var yEl: js.html.TextAreaElement = cast Browser.document.getElementById("yInput");
        var xtEl: js.html.InputElement   = cast Browser.document.getElementById("xTestInput");
        if (xEl == null || yEl == null) return;
        try {
            var xs = xEl.value.split(",").map(s -> Std.parseFloat(StringTools.trim(s)));
            var ys = yEl.value.split(",").map(s -> Std.parseFloat(StringTools.trim(s)));
            var pts = DataLoader.fromArrays(xs, ys);
            var xt = (xtEl != null && xtEl.value != "") ? Std.parseFloat(xtEl.value) : null;
            runInterpolation(pts, xt, null);
        } catch (e: String) { showError(e); }
    }

    // ── Генерация по функции ─────────────────────────────────────────
    static function runGenerate() {
        var fSel: js.html.SelectElement = cast Browser.document.getElementById("funcSelect");
        var aEl:  js.html.InputElement  = cast Browser.document.getElementById("genA");
        var bEl:  js.html.InputElement  = cast Browser.document.getElementById("genB");
        var nEl:  js.html.InputElement  = cast Browser.document.getElementById("genN");
        var xtEl: js.html.InputElement  = cast Browser.document.getElementById("xTestInput");
        try {
            var idx  = fSel != null ? fSel.selectedIndex : 0;
            var func = [GeneratorFunction.SinX, GeneratorFunction.CosX,
                        GeneratorFunction.ExpX,  GeneratorFunction.X2][idx];
            var a = aEl != null ? Std.parseFloat(aEl.value) : 0.0;
            var b = bEl != null ? Std.parseFloat(bEl.value) : Math.PI;
            var n = nEl != null ? Std.parseInt(nEl.value)   : 7;
            var pts = DataLoader.generate(func, a, b, n);
            var xt = (xtEl != null && xtEl.value != "") ? Std.parseFloat(xtEl.value) : null;
            runInterpolation(pts, xt, func);
        } catch (e: String) { showError(e); }
    }

    // ── Главная функция вычисления ───────────────────────────────────
    static function runInterpolation(points: Array<DataPoint>,
                                     ?xTest: Float,
                                     ?func: GeneratorFunction) {
        currentPoints = points;
        currentFunc   = func;

        var sorted = DataLoader.sortByX(points);
        var n      = sorted.length;
        var isEq   = DataLoader.isEquallySpaced(sorted);
        var h      = isEq ? DataLoader.getStep(sorted) : 0.0;
        var dd     = DifferenceTable.dividedDifferences(sorted);
        var fd     = isEq ? DifferenceTable.finiteDifferences(sorted) : null;
        var ci     = Std.int(n / 2);
        var liB    = Std.int(Math.max(0, ci - 1));

        if (xTest == null)
            xTest = (sorted[0].x + sorted[n - 1].x) / 2.0;

        var exact = (func != null) ? DataLoader.evalFunc(func, xTest) : Math.NaN;

        // ── HTML вывод ───────────────────────────────────────────────
        var sb = new StringBuf();

        // Таблица разделённых разностей
        sb.add('<h3>Таблица разделённых разностей</h3>');
        sb.add('<pre class="diff-table">' + DifferenceTable.printDividedDifferences(sorted, dd) + '</pre>');

        // Таблица конечных разностей (только для равноотстоящих)
        if (fd != null) {
            sb.add('<h3>Таблица конечных разностей</h3>');
            sb.add('<pre class="diff-table">' + DifferenceTable.printFiniteDifferences(sorted, fd) + '</pre>');
        } else {
            sb.add('<p class="note">Узлы неравноотстоящие — таблица конечных разностей не применяется.</p>');
        }

        // Таблица результатов
        sb.add('<h3>Значения при x* = ' + fmt(xTest) + '</h3>');
        sb.add('<table class="res-table">');
        sb.add('<thead><tr><th>Метод</th><th>Значение</th>'
            + (Math.isNaN(exact) ? '' : '<th>|Погрешность|</th>')
            + '</tr></thead><tbody>');

        function row(name: String, val: Float) {
            var err = Math.isNaN(exact) ? '' : '<td>' + fmt(Math.abs(val - exact)) + '</td>';
            sb.add('<tr><td>' + name + '</td><td class="val">' + fmt(val) + '</td>' + err + '</tr>');
        }

        row("Лагранж", Lagrange.interpolate(sorted, xTest));
        row("Ньютон разд. (→)", Newton.dividedForward(sorted, dd, xTest));
        row("Ньютон разд. (←)", Newton.dividedBackward(sorted, dd, xTest));
        if (fd != null) {
            row("Ньютон кон. (→)", Newton.finiteForward(sorted, fd, h, xTest));
            row("Ньютон кон. (←)", Newton.finiteBackward(sorted, fd, h, xTest));
            row("Стирлинг", Stirling.interpolate(sorted, fd, h, ci, xTest));
            row("Бессель",  Bessel.interpolate(sorted, fd, h, liB, xTest));
        }
        if (!Math.isNaN(exact)) {
            sb.add('<tr class="exact-row"><td><b>Точное: '
                + DataLoader.funcName(func) + '</b></td><td class="val"><b>'
                + fmt(exact) + '</b></td><td>—</td></tr>');
        }
        sb.add('</tbody></table>');

        // Применимость центральных формул
        if (fd != null) {
            var tS = (xTest - sorted[ci].x) / h;
            var tB = (xTest - sorted[liB].x) / h;
            sb.add('<p class="note">');
            sb.add('Стирлинг: |t| = ' + fmt(Math.abs(tS))
                + (Math.abs(tS) <= 0.25 ? ' ✓ (|t|≤0.25)' : ' ⚠ (применять при |t|≤0.25)'));
            sb.add(' &nbsp;|&nbsp; ');
            sb.add('Бессель: |t| = ' + fmt(Math.abs(tB))
                + (Math.abs(tB) >= 0.25 && Math.abs(tB) <= 0.75
                    ? ' ✓ (0.25≤|t|≤0.75)' : ' ⚠ (применять при 0.25≤|t|≤0.75)'));
            sb.add('</p>');

            // Подробный разбор Стирлинга
            sb.add('<details><summary>Стирлинг</summary>');
            sb.add('<pre class="detail">' + stirlingDetail(sorted, fd, h, ci, xTest) + '</pre>');
            sb.add('</details>');

            // Подробный разбор Бесселя
            sb.add('<details><summary>Бессель</summary>');
            sb.add('<pre class="detail">' + besselDetail(sorted, fd, h, liB, xTest) + '</pre>');
            sb.add('</details>');
        }

        if (outputEl != null) outputEl.innerHTML = sb.toString();

        // ── График ──────────────────────────────────────────────────
        drawPlot(sorted, xTest, func, dd);
    }

    // ── Стирлинг — текстовый разбор ─────────────────────────────────
    static function stirlingDetail(pts: Array<DataPoint>, fd: Array<Array<Float>>,
                                   h: Float, ci: Int, x: Float): String {
        var t  = (x - pts[ci].x) / h;
        var n  = pts.length;
        var m  = Std.int(Math.min(ci, n - 1 - ci));
        var sb = new StringBuf();
        function g(off: Int, ord: Int): Float {
            var i = ci + off;
            return (i < 0 || i >= n || ord >= n - i) ? 0.0 : fd[i][ord];
        }
        sb.add('Центральный узел x0 = ' + fmt(pts[ci].x) + '\n');
        sb.add('t = (' + fmt(x) + ' - ' + fmt(pts[ci].x) + ') / ' + fmt(h) + ' = ' + fmt(t) + '\n');
        sb.add('Условие: |t| ≤ 0.25 → |t| = ' + fmt(Math.abs(t))
            + (Math.abs(t) <= 0.25 ? '  ✓' : '  ⚠') + '\n\n');
        sb.add('P(x) = y0\n');
        sb.add('  y0 = ' + fmt(g(0, 0)) + '\n');
        if (m >= 1) {
            var avg1 = (g(-1,1)+g(0,1))/2.0;
            sb.add('+ t*(Δy_{-1}+Δy_0)/2   = ' + fmt(t) + '*' + fmt(avg1) + ' = ' + fmt(t*avg1) + '\n');
            sb.add('+ t²/2*Δ²y_{-1}        = ' + fmt(t*t/2.0) + '*' + fmt(g(-1,2)) + ' = ' + fmt(t*t/2.0*g(-1,2)) + '\n');
        }
        if (m >= 2) {
            var c3 = t*(t*t-1.0)/6.0; var avg3 = (g(-2,3)+g(-1,3))/2.0;
            sb.add('+ t(t²-1)/6*(Δ³y_{-2}+Δ³y_{-1})/2 = ' + fmt(c3) + '*' + fmt(avg3) + ' = ' + fmt(c3*avg3) + '\n');
            var c4 = t*t*(t*t-1.0)/24.0;
            sb.add('+ t²(t²-1)/24*Δ⁴y_{-2}             = ' + fmt(c4) + '*' + fmt(g(-2,4)) + ' = ' + fmt(c4*g(-2,4)) + '\n');
        }
        sb.add('─────────────────────\n');
        sb.add('P(' + fmt(x) + ') = ' + fmt(Stirling.interpolate(pts, fd, h, ci, x)));
        return sb.toString();
    }

    // ── Бессель — текстовый разбор ───────────────────────────────────
    static function besselDetail(pts: Array<DataPoint>, fd: Array<Array<Float>>,
                                  h: Float, li: Int, x: Float): String {
        var t  = (x - pts[li].x) / h;
        var n  = pts.length;
        var mL = li; var mR = n - 2 - li;
        var m  = Std.int(Math.min(mL, mR));
        var sb = new StringBuf();
        function g(off: Int, ord: Int): Float {
            var i = li + off;
            return (i < 0 || i >= n || ord >= n - i) ? 0.0 : fd[i][ord];
        }
        var li1 = Std.int(Math.min(li+1, n-1));
        sb.add('Центральный интервал: [' + fmt(pts[li].x) + ', ' + fmt(pts[li1].x) + ']\n');
        sb.add('t = (' + fmt(x) + ' - ' + fmt(pts[li].x) + ') / ' + fmt(h) + ' = ' + fmt(t) + '\n');
        sb.add('Условие: 0.25≤|t|≤0.75 → |t| = ' + fmt(Math.abs(t))
            + (Math.abs(t) >= 0.25 && Math.abs(t) <= 0.75 ? '  ✓' : '  ⚠') + '\n\n');
        sb.add('P(x) =\n');
        sb.add('  (y0+y1)/2              = (' + fmt(g(0,0))+'+'+fmt(g(1,0))+')/2 = '+fmt((g(0,0)+g(1,0))/2.0)+'\n');
        sb.add('+ (t-½)*Δy0             = '+fmt(t-0.5)+'*'+fmt(g(0,1))+' = '+fmt((t-0.5)*g(0,1))+'\n');
        if (m >= 1) {
            var c2=t*(t-1.0)/2.0; var avg2=(g(-1,2)+g(0,2))/2.0;
            sb.add('+ t(t-1)/2*(Δ²y_{-1}+Δ²y0)/2 = '+fmt(c2)+'*'+fmt(avg2)+' = '+fmt(c2*avg2)+'\n');
            var c3=(t-0.5)*t*(t-1.0)/6.0;
            sb.add('+ (t-½)t(t-1)/6*Δ³y_{-1}      = '+fmt(c3)+'*'+fmt(g(-1,3))+' = '+fmt(c3*g(-1,3))+'\n');
        }
        if (m >= 2) {
            var c4=t*(t-1.0)*(t+1.0)*(t-2.0)/24.0; var avg4=(g(-2,4)+g(-1,4))/2.0;
            sb.add('+ t(t-1)(t+1)(t-2)/24*(Δ⁴y_{-2}+Δ⁴y_{-1})/2 = '+fmt(c4)+'*'+fmt(avg4)+' = '+fmt(c4*avg4)+'\n');
        }
        sb.add('─────────────────────\n');
        sb.add('P(' + fmt(x) + ') = ' + fmt(Bessel.interpolate(pts, fd, h, li, x)));
        return sb.toString();
    }

    // ── График (Canvas) ──────────────────────────────────────────────
    static function drawPlot(points: Array<DataPoint>, xTest: Float,
                              ?func: GeneratorFunction,
                              ?dd: Array<Array<Float>>) {
        if (canvas == null || ctx == null) return;

        var W = canvas.width;
        var H = canvas.height;
        var pad = 45;

        var xMin = points[0].x;
        var xMax = points[points.length - 1].x;
        var allY = points.map(p -> p.y);
        var yMin = Lambda.fold(allY, Math.min, allY[0]);
        var yMax = Lambda.fold(allY, Math.max, allY[0]);
        var yp   = (yMax - yMin) * 0.15;
        yMin -= yp; yMax += yp;
        if (Math.abs(yMax - yMin) < 1e-10) { yMin -= 1; yMax += 1; }

        var tx = function(x: Float) return pad + (x - xMin) / (xMax - xMin) * (W - 2 * pad);
        var ty = function(y: Float) return H - pad - (y - yMin) / (yMax - yMin) * (H - 2 * pad);

        ctx.clearRect(0, 0, W, H);
        ctx.fillStyle = "#111827"; ctx.fillRect(0, 0, W, H);

        // Сетка
        ctx.strokeStyle = "#1f2937"; ctx.lineWidth = 1;
        for (i in 0...9) {
            var cx = tx(xMin + i * (xMax - xMin) / 8);
            ctx.beginPath(); ctx.moveTo(cx, pad); ctx.lineTo(cx, H - pad); ctx.stroke();
            var cy = ty(yMin + i * (yMax - yMin) / 8);
            ctx.beginPath(); ctx.moveTo(pad, cy); ctx.lineTo(W - pad, cy); ctx.stroke();
        }

        // Подписи осей X
        ctx.fillStyle = "#6b7280"; ctx.font = "10px monospace"; ctx.textAlign = "center";
        for (i in 0...5) {
            var xv = xMin + i * (xMax - xMin) / 4;
            ctx.fillText(fmt(xv).substr(0, 6), tx(xv), H - pad + 14);
        }

        // Ось X (y=0)
        ctx.strokeStyle = "#374151"; ctx.lineWidth = 1;
        if (yMin <= 0 && yMax >= 0) {
            ctx.beginPath(); ctx.moveTo(pad, ty(0)); ctx.lineTo(W - pad, ty(0)); ctx.stroke();
        }

        // ── Точная функция ──
        if (func != null) {
            ctx.strokeStyle = "#10b981"; ctx.lineWidth = 2; ctx.setLineDash([]);
            ctx.beginPath();
            var started = false;
            for (i in 0...301) {
                var xv = xMin + i * (xMax - xMin) / 300;
                var yv = DataLoader.evalFunc(func, xv);
                if (!Math.isFinite(yv)) { started = false; continue; }
                if (!started) { ctx.moveTo(tx(xv), ty(yv)); started = true; }
                else ctx.lineTo(tx(xv), ty(yv));
            }
            ctx.stroke();
        }

        // ── Полином Лагранжа ──
        ctx.strokeStyle = "#ef4444"; ctx.lineWidth = 2; ctx.setLineDash([6.0, 3.0]);
        ctx.beginPath();
        var startedL = false;
        for (i in 0...301) {
            var xv = xMin + i * (xMax - xMin) / 300;
            try {
                var yv = Lagrange.interpolate(points, xv);
                if (!Math.isFinite(yv) || Math.abs(yv) > 1e8) { startedL = false; continue; }
                if (!startedL) { ctx.moveTo(tx(xv), ty(yv)); startedL = true; }
                else ctx.lineTo(tx(xv), ty(yv));
            } catch (_: Dynamic) { startedL = false; }
        }
        ctx.stroke();

        // ── Полином Ньютона (разд. разности, вперёд) ──
        if (dd != null) {
            ctx.strokeStyle = "#a78bfa"; ctx.lineWidth = 2; ctx.setLineDash([3.0, 4.0]);
            ctx.beginPath();
            var startedN = false;
            for (i in 0...301) {
                var xv = xMin + i * (xMax - xMin) / 300;
                try {
                    var yv = Newton.dividedForward(points, dd, xv);
                    if (!Math.isFinite(yv) || Math.abs(yv) > 1e8) { startedN = false; continue; }
                    if (!startedN) { ctx.moveTo(tx(xv), ty(yv)); startedN = true; }
                    else ctx.lineTo(tx(xv), ty(yv));
                } catch (_: Dynamic) { startedN = false; }
            }
            ctx.stroke();
            ctx.setLineDash([]);
        }

        ctx.setLineDash([]);

        // ── Узлы интерполяции ──
        ctx.fillStyle = "#3b82f6"; ctx.strokeStyle = "#111827"; ctx.lineWidth = 1.5;
        for (p in points) {
            ctx.beginPath(); ctx.arc(tx(p.x), ty(p.y), 5, 0, Math.PI * 2);
            ctx.fill(); ctx.stroke();
        }

        // ── Точка интерполяции ──
        if (Math.isFinite(xTest) && xTest >= xMin && xTest <= xMax) {
            var yv = Lagrange.interpolate(points, xTest);
            if (Math.isFinite(yv) && Math.abs(yv) < 1e8) {
                ctx.fillStyle = "#f59e0b"; ctx.strokeStyle = "#ffffff"; ctx.lineWidth = 2;
                ctx.beginPath(); ctx.arc(tx(xTest), ty(yv), 6, 0, Math.PI * 2);
                ctx.fill(); ctx.stroke();
                ctx.fillStyle = "#f59e0b"; ctx.font = "10px monospace"; ctx.textAlign = "left";
                ctx.fillText("(" + fmt(xTest) + ", " + fmt(yv) + ")", tx(xTest) + 8, ty(yv) - 6);
            }
        }

        // ── Легенда ──
        var lx = W - pad - 10.0; var ly = pad + 10.0;
        function leg(color: String, dash: Array<Float>, label: String) {
            ctx.strokeStyle = color; ctx.lineWidth = 2;
            ctx.setLineDash(dash);
            ctx.beginPath(); ctx.moveTo(lx - 130, ly + 3); ctx.lineTo(lx - 110, ly + 3); ctx.stroke();
            ctx.setLineDash([]);
            ctx.fillStyle = "#9ca3af"; ctx.font = "10px monospace"; ctx.textAlign = "right";
            ctx.fillText(label, lx, ly + 6);
            ly += 16;
        }
        ctx.fillStyle = "#3b82f6";
        ctx.beginPath(); ctx.arc(lx - 120, ly + 3, 4, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = "#9ca3af"; ctx.font = "10px monospace"; ctx.textAlign = "right";
        ctx.fillText("Узлы", lx, ly + 6); ly += 16;
        if (func != null) leg("#10b981", ([]:Array<Float>), "f(x) точная");
        leg("#ef4444", [6.0, 3.0], "Лагранж");
        if (dd != null) leg("#a78bfa", [3.0, 4.0], "Ньютон");
        ctx.fillStyle = "#f59e0b";
        ctx.beginPath(); ctx.arc(lx - 120, ly + 3, 5, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = "#9ca3af"; ctx.textAlign = "right";
        ctx.fillText("x*", lx, ly + 6);
    }

    static function showError(msg: String) {
        if (outputEl != null)
            outputEl.innerHTML = '<div class="error-box">Ошибка: ' + msg + '</div>';
    }

    static function fmt(v: Float) return DifferenceTable.fmt(v);
}
