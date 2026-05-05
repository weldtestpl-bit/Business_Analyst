1. Простой группирующий запрос

Задача: вывести количество аренд по каждой станции за последнюю неделю.

-- Запрос 1: Количество аренд, начатых на каждой станции за последние 7 дней
SELECT
    s.station_name,
    COUNT(r.rent_id) AS rent_count
FROM rents r
JOIN stations s ON r.station_id = s.station_id
WHERE r.start_time >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY s.station_id, s.station_name
ORDER BY rent_count DESC;

Что показывает: позволит менеджменту определить самые загруженные станции и принять решение о перераспределении велосипедов.


2. Средняя длительность поездки по часам дня

Задача: понять, в какое время суток поездки самые долгие (например, утром люди едут дольше на работу?).

-- Запрос 2: Средняя длительность поездки (в минутах) в зависимости от часа начала поездки
SELECT
    EXTRACT(HOUR FROM start_time) AS hour_of_day,
    AVG(EXTRACT(EPOCH FROM (end_time - start_time)) / 60) AS avg_duration_minutes
FROM rents
WHERE end_time IS NOT NULL
  AND start_time >= CURRENT_DATE - INTERVAL '90 days'  -- последние 3 месяца для статистики
GROUP BY EXTRACT(HOUR FROM start_time)
ORDER BY hour_of_day;Пояснение:

EXTRACT(HOUR FROM start_time) — выделяет час (0–23) из времени начала.

EXTRACT(EPOCH FROM (end_time - start_time)) — разница в секундах, делим на 60 → минуты.
Вывод: пиковые часы по длительности (например, утренние поездки могут быть длиннее из-за «последней мили»).


3. Ретеншн (удержание) – доля пользователей, сделавших повторную аренду в течение 7 дней

Задача: оценить лояльность пользователей.

-- Запрос 3: Доля пользователей, совершивших повторную аренду в течение 7 дней после первой поездки
WITH first_rent AS (
    SELECT
        user_id,
        MIN(start_time) AS first_rent_time
    FROM rents
    GROUP BY user_id
),
repeat_rent AS (
    SELECT
        r.user_id,
        r.start_time,
        fr.first_rent_time,
        CASE
            WHEN r.start_time > fr.first_rent_time
             AND r.start_time <= fr.first_rent_time + INTERVAL '7 days'
            THEN 1
            ELSE 0
        END AS is_return_within_7_days
    FROM rents r
    JOIN first_rent fr ON r.user_id = fr.user_id
)
SELECT
    COUNT(DISTINCT user_id) AS total_users,
    SUM(is_return_within_7_days) AS users_returned_within_7_days,
    ROUND(100.0 * SUM(is_return_within_7_days) / COUNT(DISTINCT user_id), 2) AS retention_rate_percent
FROM repeat_rent;

Что показывает: процент новых пользователей, которые вернулись в сервис в течение недели после первой поездки.


4. Анализ выручки в разрезе тарифов

Предположим: есть таблица tariffs (tariff_id, tariff_name, price_per_minute или фиксированная стоимость) и в таблице rents есть поле tariff_id.

-- Запрос 4: Общая выручка и количество аренд по каждому тарифу
SELECT
    t.tariff_name,
    COUNT(r.rent_id) AS total_rents,
    SUM(r.cost) AS total_revenue,
    ROUND(AVG(r.cost), 2) AS avg_revenue_per_rent
FROM rents r
JOIN tariffs t ON r.tariff_id = t.tariff_id
WHERE r.end_time IS NOT NULL   -- только завершённые поездки
GROUP BY t.tariff_id, t.tariff_name
ORDER BY total_revenue DESC;

Что показывает: какой тариф (подписка / разовый / абонемент) приносит больше денег.


5. Оконная функция – ранжирование пользователей по количеству поездок за сезон

Задача: выделить топ-100 самых активных пользователей для программы лояльности.

-- Запрос 5: Ранжирование пользователей по количеству поездок за текущий сезон (например, последние 6 месяцев)
WITH user_trips AS (
    SELECT
        user_id,
        COUNT(rent_id) AS trip_count
    FROM rents
    WHERE start_time >= DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '6 months'
      AND end_time IS NOT NULL
    GROUP BY user_id
)
SELECT
    user_id,
    trip_count,
    RANK() OVER (ORDER BY trip_count DESC) AS rank,
    DENSE_RANK() OVER (ORDER BY trip_count DESC) AS dense_rank,
    ROW_NUMBER() OVER (ORDER BY trip_count DESC) AS row_num
FROM user_trips
ORDER BY trip_count DESC
LIMIT 100;

Возможное расширение: добавить имя пользователя, если есть таблица users с user_name.
Что показывает: ранжированный список самых активных пользователей для отправки им специальных предложений или наград.