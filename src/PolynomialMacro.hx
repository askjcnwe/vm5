/**
 * Macro/PolynomialMacro.hx
 * ================================================================
 * HAXE COMPILE-TIME MACRO — генерация полинома Ньютона.
 *
 * КАК РАБОТАЕТ MACRO В HAXE:
 * ----------------------------
 * Haxe macros — это код, выполняемый на этапе компиляции (compile-time).
 * Они оперируют абстрактным синтаксическим деревом (AST) программы.
 * Macro-функция получает массив коэффициентов (разделённых разностей)
 * и узлов, и ГЕНЕРИРУЕТ выражение Haxe AST прямо во время компиляции —
 * это выражение встраивается в код как будто вы написали его вручную.
 *
 * ЧТО ИМЕННО ГЕНЕРИРУЕТСЯ:
 * --------------------------
 * При вызове:
 *   var f = PolynomialMacro.buildNewton([1.25, 22.6, -65.3, 214.941],
 *                                        [0.15, 0.2, 0.33, 0.47]);
 *
 * Macro генерирует функцию (x: Float) -> Float, эквивалентную:
 *   function(x: Float): Float {
 *     return 1.25
 *       + 22.6 * (x - 0.15)
 *       + (-65.3) * (x - 0.15) * (x - 0.2)
 *       + 214.941 * (x - 0.15) * (x - 0.2) * (x - 0.33);
 *   }
 *
 * Это происходит НА ЭТАПЕ КОМПИЛЯЦИИ — никаких массивов или циклов
 * в рантайме не создаётся. Компилятор может дополнительно оптимизировать
 * константные выражения.
 *
 * ВАЖНО для компиляции:
 * Этот файл должен находиться в пути компилятора.
 * При компиляции в C++: haxe build-cpp.hxml
 * При компиляции в JS:  haxe build-js.hxml
 * ================================================================
 */

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
#end

class PolynomialMacro {

    /**
     * MACRO: Генерирует функцию интерполяционного полинома Ньютона
     * с подстановкой коэффициентов на этапе компиляции.
     *
     * Формула Ньютона 1-го вида (вперёд):
     * N_n(x) = c[0] + c[1]*(x-x[0]) + c[2]*(x-x[0])*(x-x[1]) + ...
     * где c[k] = f(x_0, x_1, ..., x_k) — разделённые разности
     *     x[k] = x_k — узлы интерполяции
     *
     * Использование:
     *   // coeffs = [f(x0), f(x0,x1), f(x0,x1,x2), ...]
     *   // nodes  = [x0, x1, x2, ...]
     *   var poly = PolynomialMacro.buildNewton(coeffs, nodes);
     *   var result = poly(0.22); // вызов как обычная функция
     *
     * @param coeffs массив коэффициентов (разделённых разностей верхней строки)
     * @param nodes  массив узлов x_0, x_1, ..., x_{n-1}
     * @return функция типа (Float) -> Float, вычисляющая полином
     */
    public static macro function buildNewton(coeffs: Array<Float>, nodes: Array<Float>): Expr {
        #if macro
        var n = coeffs.length;
        if (n == 0) {
            Context.error("PolynomialMacro.buildNewton: массив коэффициентов пуст!", Context.currentPos());
        }
        if (nodes.length < n - 1) {
            Context.error('PolynomialMacro.buildNewton: нужно минимум ${n-1} узлов для ${n} коэффициентов!', Context.currentPos());
        }

        var pos = Context.currentPos();

        // Шаг 1: Строим выражение для полинома Ньютона.
        // Используем форму Горнера для эффективности:
        // N_n(x) = c[0] + (x-x[0]) * (c[1] + (x-x[1]) * (c[2] + ... (x-x[n-2])*c[n-1]...))
        //
        // Начинаем с самого правого коэффициента и идём справа налево.

        // expr = c[n-1]
        var expr: Expr = macro $v{coeffs[n - 1]};

        // Идём справа налево: k = n-2, n-3, ..., 0
        var k = n - 2;
        while (k >= 0) {
            // expr = c[k] + (x - nodes[k]) * expr
            var coeff = coeffs[k];
            var node  = nodes[k];
            expr = macro $v{coeff} + (x - $v{node}) * $expr;
            k--;
        }

        // Шаг 2: Оборачиваем в анонимную функцию (x: Float) -> Float
        var funcExpr: Expr = {
            expr: EFunction(FAnonymous, {
                args: [{
                    name: "x",
                    type: (macro : Float),
                    opt: false,
                    meta: [],
                    value: null
                }],
                ret: (macro : Float),
                expr: macro return $expr,
                params: []
            }),
            pos: pos
        };

        // Возвращаем сгенерированное выражение — оно встраивается в вызывающий код
        return funcExpr;
        #end
    }

    /**
     * MACRO: Генерирует функцию полинома Ньютона С КОНЕЧНЫМИ РАЗНОСТЯМИ (вперёд).
     *
     * Формула: N_n(x) = y_0 + t*Δy_0 + t(t-1)/2!*Δ²y_0 + ...
     * где t = (x - x0) / h
     *
     * Генерирует развёрнутый код без циклов:
     *   function(x: Float): Float {
     *     var t = (x - x0) / h;
     *     return y0 + t*dy0 + t*(t-1)/2.0*d2y0 + ...;
     *   }
     *
     * @param y0    значение y_0
     * @param diffs массив конечных разностей: [Δy_0, Δ²y_0, Δ³y_0, ...]
     * @param x0    значение x_0
     * @param h     шаг интерполирования
     */
    public static macro function buildNewtonFinite(y0: Float, diffs: Array<Float>, x0: Float, h: Float): Expr {
        #if macro
        var n = diffs.length;
        var pos = Context.currentPos();

        // Строим выражение для t = (x - x0) / h
        // Используем стандартную форму Ньютона (не Горнера, для наглядности)

        // Начинаем с y_0
        var sumExpr: Expr = macro $v{y0};

        var tProdParts: Array<Expr> = []; // накапливаем множители t, (t-1), (t-2)...

        for (k in 0...n) {
            // Добавляем множитель (t - k) в произведение
            tProdParts.push(macro (t - $v{k * 1.0}));

            // Вычисляем k! и коэффициент
            var factK = 1;
            for (f in 1...(k + 2)) factK *= f;

            // Произведение t*(t-1)*...*(t-k)
            var prodExpr: Expr = tProdParts[0];
            for (p in 1...tProdParts.length) {
                var pe = tProdParts[p];
                prodExpr = macro $prodExpr * $pe;
            }

            var diff = diffs[k];
            var factVal: Float = factK;
            sumExpr = macro $sumExpr + ($prodExpr / $v{factVal}) * $v{diff};
        }

        // Оборачиваем в функцию с вычислением t
        var x0Expr: Float = x0;
        var hExpr:  Float = h;
        var funcBody: Expr = macro {
            var t = (x - $v{x0Expr}) / $v{hExpr};
            $sumExpr;
        };

        var funcExpr: Expr = {
            expr: EFunction(FAnonymous, {
                args: [{
                    name: "x",
                    type: (macro : Float),
                    opt: false,
                    meta: [],
                    value: null
                }],
                ret: (macro : Float),
                expr: macro return $funcBody,
                params: []
            }),
            pos: pos
        };

        return funcExpr;
        #end
    }
}
