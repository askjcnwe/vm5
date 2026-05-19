/**
 * Interpolation/Stirling.hx
 * Интерполяционный многочлен Стирлинга.
 *
 * Из 
 * Формула Стирлинга = среднее арифметическое 1-й и 2-й формул Гаусса.
 * Применяется при |t| ≤ 0.25 (t близко к 0).
 * Строится по нечётному числу узлов.
 * Центральный узел: x_0 = a.
 *
 * P_n(x) = y_0
 *   + t * (Δy_{-1} + Δy_0)/2
 *   + t²/2 * Δ²y_{-1}
 *   + t(t²-1²)/3! * (Δ³y_{-2} + Δ³y_{-1})/2
 *   + t²(t²-1²)/4! * Δ⁴y_{-2}
 *   + t(t²-1²)(t²-2²)/5! * (Δ⁵y_{-3} + Δ⁵y_{-2})/2
 *   + t²(t²-1²)(t²-2²)/6! * Δ⁶y_{-3}
 *   + ...
 *
 * Реализация опирается на таблицу конечных разностей с центрированными индексами:
 * fd[i][k] где i ∈ {0, ±1, ±2, ...} — смещение от центра.
 */

import DataLoader;
import DifferenceTable;

class Stirling {

    /**
     * Вычислить значение по формуле Стирлинга.
     *
     * Входные данные:
     *   - points: ОТСОРТИРОВАННЫЕ равноотстоящие узлы
     *   - fd: таблица конечных разностей (fd[i][k] = Δ^k y_i, i от 0)
     *   - h: шаг
     *   - centerIdx: индекс центрального узла x_0 = a в массиве points
     *   - xVal: точка интерполяции
     *
     * Ограничение применимости: |t| ≤ 0.25
     * Нечётное количество узлов вокруг центра (2m+1 узлов).
     *
     * @param points все узлы интерполяции
     * @param fd таблица конечных разностей (индексы от 0 в points)
     * @param h шаг
     * @param centerIdx индекс центра в points
     * @param xVal точка интерполяции
     */
    public static function interpolate(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, centerIdx: Int, xVal: Float): Float {
        var t = (xVal - points[centerIdx].x) / h;
        var n = points.length;

        // Вспомогательная функция: получить fd[centerIdx + offset][order]
        // с проверкой границ
        var getfd = function(offset: Int, order: Int): Float {
            var idx = centerIdx + offset;
            if (idx < 0 || idx >= n) return 0.0;
            if (order >= n - idx) return 0.0;
            return fd[idx][order];
        };

        // Определяем m — максимальное число пар от центра
        // Для points.length узлов, центр = centerIdx
        // слева: centerIdx узлов, справа: n-1-centerIdx
        var m = Std.int(Math.min(centerIdx, n - 1 - centerIdx));

        var result = getfd(0, 0); // y_0

        // Порядок 1: t * (Δy_{-1} + Δy_0) / 2
        if (m >= 1) {
            var avg1 = (getfd(-1, 1) + getfd(0, 1)) / 2.0;
            result += t * avg1;

            // Порядок 2: t²/2 * Δ²y_{-1}
            result += (t * t / 2.0) * getfd(-1, 2);
        }

        if (m >= 2) {
            // Порядок 3: t(t²-1²)/3! * (Δ³y_{-2} + Δ³y_{-1}) / 2
            var coeff3 = t * (t * t - 1.0) / factorial(3);
            var avg3 = (getfd(-2, 3) + getfd(-1, 3)) / 2.0;
            result += coeff3 * avg3;

            // Порядок 4: t²(t²-1²)/4! * Δ⁴y_{-2}
            var coeff4 = (t * t) * (t * t - 1.0) / factorial(4);
            result += coeff4 * getfd(-2, 4);
        }

        if (m >= 3) {
            // Порядок 5: t(t²-1²)(t²-2²)/5! * (Δ⁵y_{-3} + Δ⁵y_{-2}) / 2
            var coeff5 = t * (t * t - 1.0) * (t * t - 4.0) / factorial(5);
            var avg5 = (getfd(-3, 5) + getfd(-2, 5)) / 2.0;
            result += coeff5 * avg5;

            // Порядок 6: t²(t²-1²)(t²-2²)/6! * Δ⁶y_{-3}
            var coeff6 = (t * t) * (t * t - 1.0) * (t * t - 4.0) / factorial(6);
            result += coeff6 * getfd(-3, 6);
        }

        // Общий случай: продолжаем для m >= 4+
        if (m >= 4) {
            for (s in 4...(m + 1)) {
                var k2n = 2 * s - 1; // нечётный порядок 2s-1
                var k2 = 2 * s;      // чётный порядок 2s

                // Нечётный член: t * Π_{j=1}^{s-1}(t²-j²) / (2s-1)! * (Δ^{2s-1}y_{-s} + Δ^{2s-1}y_{-(s-1)}) / 2
                var prodOdd = t;
                for (j in 1...s) prodOdd *= (t * t - j * j);
                var coeffOdd = prodOdd / factorial(k2n);
                var avgOdd = (getfd(-s, k2n) + getfd(-(s-1), k2n)) / 2.0;
                result += coeffOdd * avgOdd;

                // Чётный член: t² * Π_{j=1}^{s-1}(t²-j²) / (2s)! * Δ^{2s}y_{-s}
                var prodEven = t * t;
                for (j in 1...s) prodEven *= (t * t - j * j);
                var coeffEven = prodEven / factorial(k2);
                result += coeffEven * getfd(-s, k2);
            }
        }

        return result;
    }

    /**
     * Оценка погрешности формулы Стирлинга .
     * R_n(x) ≈ h^{2n+1} * (Δ^{2n+2}y_{-n-1} + Δ^{2n+2}y_{-n}) / (2*(2n+1)!) * t(t²-1²)...(t²-n²)
     *
     * Для простоты: берём абсолютное значение следующей конечной разности как оценку.
     */
    public static function errorBound(points: Array<DataPoint>, fd: Array<Array<Float>>, h: Float, centerIdx: Int, xVal: Float): Float {
        var t = (xVal - points[centerIdx].x) / h;
        var n = points.length;
        var m = Std.int(Math.min(centerIdx, n - 1 - centerIdx));

        // Берём следующую доступную разность
        var nextOrder = 2 * m + 1;
        var delta = 0.0;
        if (centerIdx >= 1 && nextOrder < n - (centerIdx - 1)) {
            delta = fd[centerIdx - 1][nextOrder];
        }

        // t * Π(t²-j²) для j=1..m
        var prod = Math.abs(t);
        for (j in 1...(m + 1)) prod *= Math.abs(t * t - j * j);

        return Math.abs(delta) * prod / factorial(nextOrder);
    }

    /**
     * Предупреждение о применимости: |t| должен быть ≤ 0.25.
     */
    public static function checkApplicability(points: Array<DataPoint>, h: Float, centerIdx: Int, xVal: Float): String {
        var t = (xVal - points[centerIdx].x) / h;
        if (Math.abs(t) > 0.25) {
            return 'ПРЕДУПРЕЖДЕНИЕ: |t| = ${DifferenceTable.fmt(Math.abs(t))} > 0.25. ' +
                   'Формула Стирлинга применяется при |t| ≤ 0.25. ' +
                   'Рекомендуется формула Бесселя (0.25 ≤ |t| ≤ 0.75).';
        }
        return 'OK: |t| = ${DifferenceTable.fmt(Math.abs(t))} ≤ 0.25, формула Стирлинга применима.';
    }

    static function factorial(n: Int): Float {
        var f = 1.0;
        for (i in 2...(n + 1)) f *= i;
        return f;
    }
}
