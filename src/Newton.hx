/**
 * Interpolation/Newton.hx
 * Интерполяционные многочлены Ньютона — все 4 формы .
 *
 * 1. С разделёнными разностями, вперёд :
 *    N_n(x) = f(x_0) + f(x_0,x_1)(x-x_0) + f(x_0,x_1,x_2)(x-x_0)(x-x_1) + ...
 *
 * 2. С разделёнными разностями, назад :
 *    N_n(x) = f(x_n) + f(x_{n-1},x_n)(x-x_n) + f(x_{n-2},x_{n-1},x_n)(x-x_n)(x-x_{n-1}) + ...
 *
 * 3. С конечными разностями, вперёд , t = (x-x_0)/h:
 *    N_n(x) = y_0 + t*Δy_0 + t(t-1)/2!*Δ²y_0 + t(t-1)(t-2)/3!*Δ³y_0 + ...
 *
 * 4. С конечными разностями, назад , t = (x-x_n)/h:
 *    N_n(x) = y_n + t*Δy_{n-1} + t(t+1)/2!*Δ²y_{n-2} + t(t+1)(t+2)/3!*Δ³y_{n-3} + ...
 *
 * Оценка погрешности :
 *   Вперёд:  R_n ≤ |t(t-1)...(t-n)/(n+1)!| * |Δ^{n+1} y_0|
 *   Назад:   R_n ≤ |t(t+1)...(t+n)/(n+1)!| * |Δ^{n+1} y_n|
 */

import DataLoader;
import DifferenceTable;

class Newton {

    // =====================================================================
    // ФОРМЫ С РАЗДЕЛЁННЫМИ РАЗНОСТЯМИ (для неравноотстоящих узлов)
    // =====================================================================

    /**
     * Форма 1 (вперёд) с разделёнными разностями.
     * N_n(x) = f(x_0) + f(x_0,x_1)(x-x_0) + f(x_0,x_1,x_2)(x-x_0)(x-x_1) + ...
     *
     * Использует dd[0][k] — верхнюю строку таблицы разделённых разностей.
     *
     * @param points узлы интерполяции
     * @param dd таблица разделённых разностей (из DifferenceTable.dividedDifferences)
     * @param xVal точка интерполяции
     */
    public static function dividedForward(points: Array<DataPoint>, dd: Array<Array<Float>>, xVal: Float): Float {
        var n = points.length;
        var result = dd[0][0]; // f(x_0)
        var product = 1.0;

        for (k in 1...n) {
            // product *= (x - x_{k-1})
            product *= (xVal - points[k-1].x);
            // прибавляем f(x_0, ..., x_k) * (x-x_0)*(x-x_1)*...*(x-x_{k-1})
            result += dd[0][k] * product;
        }

        return result;
    }

    /**
     * Форма 2 (назад) с разделёнными разностями.
     * N_n(x) = f(x_n) + f(x_{n-1},x_n)(x-x_n) + f(x_{n-2},x_{n-1},x_n)(x-x_n)(x-x_{n-1}) + ...
     *
     * Использует dd[n-1-k][k] — нижнюю диагональ таблицы.
     *
     * @param points узлы интерполяции
     * @param dd таблица разделённых разностей
     * @param xVal точка интерполяции
     */
    public static function dividedBackward(points: Array<DataPoint>, dd: Array<Array<Float>>, xVal: Float): Float {
        var n = points.length;
        var result = dd[n-1][0]; // f(x_n)
        var product = 1.0;

        for (k in 1...n) {
            // product *= (x - x_{n-k+1}) ... (x - x_n) нарастающим образом назад
            product *= (xVal - points[n - k].x);
            result += dd[n-1-k][k] * product;
        }

        return result;
    }

    // =====================================================================
    // ФОРМЫ С КОНЕЧНЫМИ РАЗНОСТЯМИ (для равноотстоящих узлов)
    // Слайд 28 
    // =====================================================================

    /**
     * 1-я интерполяционная формула Ньютона (вперёд), .
     * Используется для левой половины отрезка [x_0, x_{n/2}].
     *
     * t = (x - x_0) / h
     * N_n(x) = y_0 + t*Δy_0 + t(t-1)/2!*Δ²y_0 + t(t-1)(t-2)/3!*Δ³y_0 + ...
     *        + t(t-1)...(t-n+1)/n! * Δⁿy_0
     *
     * @param points ОТСОРТИРОВАННЫЕ равноотстоящие узлы
     * @param fd таблица конечных разностей
     * @param h шаг интерполирования
     * @param xVal точка интерполяции
     */
    public static function finiteForward(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, xVal: Float): Float {
        var n = points.length;
        // t = (x - x_0) / h
        var t = (xVal - points[0].x) / h;

        var result = fd[0][0]; // y_0
        var tProd = 1.0;       // t*(t-1)*...*(t-k+1)
        var factorial = 1.0;

        for (k in 1...n) {
            // tProd *= (t - (k-1))
            tProd *= (t - (k - 1));
            factorial *= k;
            // += t*(t-1)*...*(t-k+1)/k! * Δ^k y_0
            result += (tProd / factorial) * fd[0][k];
        }

        return result;
    }

    /**
     * 2-я интерполяционная формула Ньютона (назад), .
     * Используется для правой половины отрезка [x_{n/2}, x_n].
     *
     * t = (x - x_n) / h
     * N_n(x) = y_n + t*Δy_{n-1} + t(t+1)/2!*Δ²y_{n-2} + t(t+1)(t+2)/3!*Δ³y_{n-3} + ...
     *        + t(t+1)...(t+n-1)/n! * Δⁿy_0
     *
     * @param points ОТСОРТИРОВАННЫЕ равноотстоящие узлы
     * @param fd таблица конечных разностей
     * @param h шаг интерполирования
     * @param xVal точка интерполяции
     */
    public static function finiteBackward(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, xVal: Float): Float {
        var n = points.length;
        var lastIdx = n - 1;
        // t = (x - x_n) / h
        var t = (xVal - points[lastIdx].x) / h;

        var result = fd[lastIdx][0]; // y_n
        var tProd = 1.0;              // t*(t+1)*...*(t+k-1)
        var factorial = 1.0;

        for (k in 1...n) {
            // tProd *= (t + (k-1))
            tProd *= (t + (k - 1));
            factorial *= k;
            // += t*(t+1)*...*(t+k-1)/k! * Δ^k y_{n-k}
            var idx = lastIdx - k;
            if (idx >= 0) {
                result += (tProd / factorial) * fd[idx][k];
            }
        }

        return result;
    }

    /**
     * Оценка погрешности для 1-й формулы Ньютона (вперёд), .
     * R_n(x) ≤ |t(t-1)...(t-n)/(n+1)!| * |Δ^{n+1} y_0|
     *
     * Если Δ^{n+1} y_0 отсутствует в таблице (n = количество узлов - 1),
     * используем последнюю доступную разность.
     */
    public static function errorForward(fd: Array<Array<Float>>, h: Float, points: Array<DataPoint>, xVal: Float): Float {
        var n = points.length - 1;
        var t = (xVal - points[0].x) / h;

        // t*(t-1)*...*(t-n)
        var tProd = 1.0;
        for (k in 0...(n+1)) {
            tProd *= (t - k);
        }
        var factorial = 1.0;
        for (k in 1...(n+2)) factorial *= k;

        // Δ^{n+1} y_0 — если n+1 < n (n = points.length - 1 — это последний индекс)
        // fd[0][n] — это последняя разность в нашей таблице
        var delta = (n < points.length) ? fd[0][n] : 0.0;

        return Math.abs(tProd / factorial) * Math.abs(delta);
    }

    /**
     * Оценка погрешности для 2-й формулы Ньютона (назад), .
     * R_n(x) ≤ |t(t+1)...(t+n)/(n+1)!| * |Δ^{n+1} y_n|
     */
    public static function errorBackward(fd: Array<Array<Float>>, h: Float, points: Array<DataPoint>, xVal: Float): Float {
        var n = points.length - 1;
        var t = (xVal - points[n].x) / h;

        // t*(t+1)*...*(t+n)
        var tProd = 1.0;
        for (k in 0...(n+1)) {
            tProd *= (t + k);
        }
        var factorial = 1.0;
        for (k in 1...(n+2)) factorial *= k;

        var delta = (n < points.length) ? fd[0][n] : 0.0;

        return Math.abs(tProd / factorial) * Math.abs(delta);
    }

    /**
     * Подробный вывод вычисления по формуле Ньютона 1-го вида (вперёд),
     * воспроизводит Пример 5 и Пример.
     */
    public static function explainFiniteForward(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, xVal: Float): String {
        var n = points.length;
        var t = (xVal - points[0].x) / h;
        var sb = new StringBuf();
        sb.add("=== 1-Я ФОРМУЛА НЬЮТОНА (конечные разности, вперёд) ===
");
        sb.add('t = (${xVal} - ${points[0].x}) / ${h} = ${DifferenceTable.fmt(t)}

');
        sb.add('N_${n-1}(x) = y_0 + t*Δy_0 + t(t-1)/2!*Δ²y_0 + ...
');
        sb.add('= ${DifferenceTable.fmt(finiteForward(points, fd, h, xVal))}
');
        return sb.toString();
    }

    public static function explainFiniteBackward(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, xVal: Float): String {
        var n = points.length;
        var t = (xVal - points[n-1].x) / h;
        var sb = new StringBuf();
        sb.add("=== 2-Я ФОРМУЛА НЬЮТОНА (конечные разности, назад) ===
");
        sb.add('t = (${xVal} - ${points[n-1].x}) / ${h} = ${DifferenceTable.fmt(t)}

');
        sb.add('N_${n-1}(x) = y_n + t*Δy_{n-1} + t(t+1)/2!*Δ²y_{n-2} + ...
');
        sb.add('= ${DifferenceTable.fmt(finiteBackward(points, fd, h, xVal))}
');
        return sb.toString();
    }
}
