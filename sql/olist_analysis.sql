-- Analiza danych e-commerce Olist (Brazylia): sprzedaż, opinie, sprzedawcy,
-- kategorie i czas dostawy. Przygotowanie danych pod Power BI.



-- Przegląd danych:

SELECT * FROM olist_order_items_dataset LIMIT 5;
-- id zamowienia, nr przedmiotu zamowienia i jego id, id sprzedawcy, najpozniejsza data nadania, cena + cena za dostawę
SELECT * FROM olist_order_payments_dataset LIMIT 5;
-- id zamowienia, numer kolejny platnosci w zamowieniu, typ platnosci, liczba rat, kwota w BRL
SELECT * FROM olist_order_reviews_dataset LIMIT 5;
-- id opinii i zamowienia, ocena, tytul i tresc, data wyslania ankiety oraz data i godzina odpowiedzi
SELECT * FROM olist_orders_dataset LIMIT 5;
-- id zamowienia i klienta, status zamowienia, data i godzina zlozenia zamowienia, kiedy platnosc jest zatwierdzona, kiedy kurier odbiera paczkę, kiedy klient odbiera paczkę oraz kiedy jest obiecana dostawa
SELECT * FROM olist_products_dataset LIMIT 5;
-- id produktu, kategoria, liczba znakow w nazwie i opisie, liczba zdjec, waga (g), dlugosc, wysokosc i szerokosc (cm)
SELECT * FROM olist_sellers_dataset LIMIT 5;
-- id sprzedawcy, jego kod pocztowy, miasto i stan
SELECT * FROM product_category_name_translation LIMIT 5;
-- kategoria produktu po portugalsku i tlumaczenie na angielski
SELECT * FROM olist_customers_dataset LIMIT 5;
-- Id kupującego i unikalne id, jego kod pocztowy - prefix, miasto i stan


SELECT LOWER(TRIM(customer_city)) AS miasto, COUNT(*) AS liczba
FROM olist_customers_dataset
WHERE customer_city REGEXP '[^a-zA-Z0-9 ''-]'
GROUP BY customer_city
ORDER BY liczba DESC; -- Brak nazw ze znakami spoza alfabetu łacińskiego w tabeli olist_customers_dataset.


-- Należy stworzyć indeksy dla tabel, aby łatwiej i szybciej się je łączyło

CREATE INDEX IF NOT EXISTS idx_order    ON olist_order_payments_dataset (order_id);

CREATE INDEX IF NOT EXISTS idx_order    ON olist_order_reviews_dataset (order_id);

CREATE INDEX IF NOT EXISTS idx_order    ON olist_orders_dataset (order_id);
CREATE INDEX IF NOT EXISTS idx_customer ON olist_orders_dataset (customer_id);

CREATE INDEX IF NOT EXISTS idx_customer ON olist_customers_dataset (customer_id);
CREATE INDEX IF NOT EXISTS idx_zip      ON olist_customers_dataset (customer_zip_code_prefix);

CREATE INDEX IF NOT EXISTS idx_zip      ON olist_geolocation_dataset (geolocation_zip_code_prefix);

CREATE INDEX IF NOT EXISTS idx_zip      ON olist_sellers_dataset (seller_zip_code_prefix);
CREATE INDEX IF NOT EXISTS idx_seller   ON olist_sellers_dataset (seller_id);

CREATE INDEX IF NOT EXISTS idx_seller   ON olist_order_items_dataset (seller_id);
CREATE INDEX IF NOT EXISTS idx_order    ON olist_order_items_dataset (order_id);
CREATE INDEX IF NOT EXISTS idx_product  ON olist_order_items_dataset (product_id);

CREATE INDEX IF NOT EXISTS idx_prod_id  ON olist_products_dataset (product_id);
CREATE INDEX IF NOT EXISTS idx_prod_cat ON olist_products_dataset (product_category_name);
CREATE INDEX IF NOT EXISTS idx_trans    ON product_category_name_translation (product_category_name);


-- -- -- -- -- -- -- -- -- -- -- -- -- 1. Pareto -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --


-- Stworzony zostanie widok z miastem sprzedającego oraz kupującego, kosztem zamówienia oraz dostawy.
CREATE OR REPLACE VIEW seller_to_customer AS
SELECT  o.order_id,
        s.seller_city                       AS miasto_sprzedawcy, 
        s.seller_state                      AS stan_sprzedawcy,
        c.customer_city                     AS miasto_kupujacego,
        c.customer_state                    AS stan_kupujacego,
        oi.price                            AS koszt_zamowienia, 
        oi.freight_value                    AS koszt_dostawy, 
        ROUND(oi.price+oi.freight_value, 2) AS laczny_koszt

FROM olist_sellers_dataset s
JOIN olist_order_items_dataset oi   ON  s.seller_id    = oi.seller_id
JOIN olist_orders_dataset o         ON  oi.order_id    = o.order_id
JOIN olist_customers_dataset c      ON  o.customer_id  = c.customer_id
WHERE o.order_status <> 'canceled';

SELECT * FROM seller_to_customer ORDER BY laczny_koszt DESC LIMIT 20;

-- laczny przychod z zamowien i sredni koszt wysylki w zaleznosci od stanu sprzedawcy:
SELECT stan_sprzedawcy,
       ROUND(SUM(koszt_zamowienia), 2) AS laczny_przychod,
       ROUND(AVG(koszt_dostawy), 2)    AS sredni_koszt_wysylki
FROM seller_to_customer
GROUP BY stan_sprzedawcy
ORDER BY laczny_przychod DESC;


-- laczny przychod z zamowien i sredni koszt wysylki w zaleznosci od miasta sprzedającego:
SELECT miasto_sprzedawcy,
       ROUND(SUM(koszt_zamowienia), 2) AS laczny_przychod,
       ROUND(AVG(koszt_dostawy), 2)    AS sredni_koszt_wysylki
FROM seller_to_customer
GROUP BY miasto_sprzedawcy
HAVING laczny_przychod > 1000
ORDER BY laczny_przychod DESC;

-- Statystyki i analiza Pareto stanów sprzedawców: 

CREATE OR REPLACE VIEW seller_state_orders AS
SELECT ROW_NUMBER() OVER (ORDER BY SUM(wartosc_zamowienia) DESC)   AS ranking,
       seller_state                                                AS wysylka_region_stan,
       COUNT(*)                                                    AS zamowienia,
       ROUND(SUM(wartosc_zamowienia), 2)                           AS suma_wartosci_zamowien,
       ROUND(AVG(wartosc_zamowienia), 2)                           AS srednia_wartosc_zamowienia,
       ROUND(AVG(koszt_wysylki), 2)                                AS sredni_koszt_wysylki,
       ROUND(AVG(wartosc_zamowienia)+AVG(koszt_wysylki), 2)        AS sredni_laczny_koszt,
       ROUND(100 * SUM(wartosc_zamowienia)
                 / SUM(SUM(wartosc_zamowienia)) OVER (), 2)        AS udzial_proc,
       ROUND(100 * SUM(SUM(wartosc_zamowienia)) OVER
                     (ORDER BY SUM(wartosc_zamowienia) DESC ROWS UNBOUNDED PRECEDING)
                 / SUM(SUM(wartosc_zamowienia)) OVER (), 2)        AS udzial_narastajaco_proc
FROM (
  SELECT o.order_id, s.seller_state,
         SUM(oi.price)         AS wartosc_zamowienia,
         SUM(oi.freight_value) AS koszt_wysylki
  FROM olist_order_items_dataset oi
  JOIN olist_orders_dataset o  ON o.order_id   = oi.order_id
  JOIN olist_sellers_dataset s ON oi.seller_id = s.seller_id
  WHERE o.order_status <> 'canceled'
  GROUP BY o.order_id, s.seller_state
) t
GROUP BY seller_state;

SELECT * FROM seller_state_orders ORDER BY ranking;

-- 3 stany odpowiadają za ponad 80% (81,11%) wartości sprzedaży - SP (Sao Paulo), PR (Parana), MG (Minas Gerais).

-- Statystyki stanów odbierających

CREATE OR REPLACE VIEW customer_state_orders AS
SELECT ROW_NUMBER() OVER (ORDER BY SUM(wartosc_zamowienia) DESC)   AS ranking,
       customer_state                                              AS odbior_region_stan,
       COUNT(*)                                                    AS zamowienia,
       ROUND(SUM(wartosc_zamowienia), 2)                           AS suma_wartosci_zamowien,
       ROUND(AVG(wartosc_zamowienia), 2)                           AS srednia_wartosc_zamowienia,
       ROUND(AVG(koszt_wysylki), 2)                                AS sredni_koszt_wysylki,
       ROUND(AVG(wartosc_zamowienia)+AVG(koszt_wysylki), 2)        AS sredni_laczny_koszt,
       ROUND(100 * SUM(wartosc_zamowienia)
                 / SUM(SUM(wartosc_zamowienia)) OVER (), 2)        AS udzial_proc,
       ROUND(100 * SUM(SUM(wartosc_zamowienia)) OVER
                     (ORDER BY SUM(wartosc_zamowienia) DESC ROWS UNBOUNDED PRECEDING)
                 / SUM(SUM(wartosc_zamowienia)) OVER (), 2)        AS udzial_narastajaco_proc
FROM (
  SELECT o.order_id, c.customer_state,
         SUM(oi.price)         AS wartosc_zamowienia,
         SUM(oi.freight_value) AS koszt_wysylki
  FROM olist_order_items_dataset oi
  JOIN olist_orders_dataset o    ON o.order_id = oi.order_id
  JOIN olist_customers_dataset c ON c.customer_id = o.customer_id
  WHERE o.order_status <> 'canceled'
  GROUP BY o.order_id, c.customer_state
) t
GROUP BY customer_state;

SELECT * FROM customer_state_orders ORDER BY udzial_proc DESC;

-- Za ponad 80% (81,47%) wartości sprzedaży odpowiadają klienci z 7 stanów. 


-- Analiza Pareto miast klientów:

CREATE OR REPLACE VIEW pareto_miasta AS
SELECT
  ROW_NUMBER() OVER (ORDER BY przychod DESC)              AS ranking,
  customer_state                                          AS stan,
  customer_city                                           AS miasto,
  przychod,
  ROUND(100 * przychod / SUM(przychod) OVER (), 2)        AS udzial_proc,
  ROUND(100 * SUM(przychod) OVER (ORDER BY przychod DESC
                                  ROWS UNBOUNDED PRECEDING)
            / SUM(przychod) OVER (), 2)                   AS udzial_narastajaco_proc
FROM (
  SELECT c.customer_state, c.customer_city,
         ROUND(SUM(oi.price), 2) AS przychod
  FROM olist_order_items_dataset oi
  JOIN olist_orders_dataset o    ON o.order_id = oi.order_id
  JOIN olist_customers_dataset c ON c.customer_id = o.customer_id
  WHERE o.order_status <> 'canceled'
  GROUP BY c.customer_state, c.customer_city
) t;
SELECT * FROM pareto_miasta;

-- 80,01% przychodu z zamówień generują klienci z 377 miast.

SELECT MIN(CASE WHEN udzial_narastajaco_proc >= 80 THEN ranking END) AS miast_na_80_proc,
       MAX(ranking)                                                  AS wszystkich_miast
FROM pareto_miasta;


SELECT ROUND(SUM(udzial_proc), 1) AS top3_miast_proc FROM pareto_miasta WHERE ranking <= 3;
-- Trzy największe miasta klientów (São Paulo, Rio de Janeiro, Belo Horizonte) dają łącznie ok. 24% wartości zamówień.

-- Analiza Pareto miast sprzedawcow:

CREATE OR REPLACE VIEW pareto_miasta_sprzedawcow AS
SELECT
  ROW_NUMBER() OVER (ORDER BY przychod DESC)              AS ranking,
  seller_state                                            AS stan,
  seller_city                                             AS miasto,
  przychod,
  ROUND(100 * przychod / SUM(przychod) OVER (), 2)        AS udzial_proc,
  ROUND(100 * SUM(przychod) OVER (ORDER BY przychod DESC
                                  ROWS UNBOUNDED PRECEDING)
            / SUM(przychod) OVER (), 2)                   AS udzial_narastajaco_proc
FROM (
  SELECT s.seller_state, s.seller_city,
         ROUND(SUM(oi.price), 2) AS przychod
  FROM olist_order_items_dataset oi
  JOIN olist_orders_dataset o  ON o.order_id   = oi.order_id
  JOIN olist_sellers_dataset s ON s.seller_id  = oi.seller_id
  WHERE o.order_status <> 'canceled'
  GROUP BY s.seller_state, s.seller_city
) t;

SELECT * FROM pareto_miasta_sprzedawcow;

-- Za 80,08% przychodu z zamówień odpowiadają 74 miasta sprzedawców.

SELECT MIN(CASE WHEN udzial_narastajaco_proc >= 80 THEN ranking END) AS miast_na_80_proc,
       MAX(ranking)                                                  AS wszystkich_miast
FROM pareto_miasta_sprzedawcow;


-- Podział stanów odbiorców na top 3 najpopularniejsze miasta

CREATE OR REPLACE VIEW customer_city_top3 AS
SELECT *
FROM (
  SELECT c.customer_state                         AS stan,
         c.customer_city                          AS miasto,
         COUNT(DISTINCT o.order_id)               AS zamowienia,
         ROUND(SUM(oi.price), 2)                  AS przychod,
         ROW_NUMBER() OVER (PARTITION BY c.customer_state
                            ORDER BY COUNT(DISTINCT o.order_id) DESC, SUM(oi.price) DESC) AS rn
  FROM olist_order_items_dataset oi
  JOIN olist_orders_dataset o    ON o.order_id = oi.order_id
  JOIN olist_customers_dataset c ON c.customer_id = o.customer_id
  WHERE o.order_status <> 'canceled'
  GROUP BY c.customer_state, c.customer_city
) t
WHERE rn <= 3;

SELECT * FROM customer_city_top3;


-- Jaka jest różnica pomiędzy zamówieniami wysłanymi z tego samego stanu, a z innego?


CREATE OR REPLACE VIEW same_vs_other_state AS
SELECT CASE WHEN c.customer_state = s.seller_state
            THEN 'Ten sam stan' ELSE 'Inny stan' END AS relacja,
       COUNT(*)                        AS pozycje,
       ROUND(AVG(oi.price), 2)         AS srednia_cena,
       ROUND(AVG(oi.freight_value), 2) AS sredni_koszt_dostawy,
       COUNT(DISTINCT o.order_id)      AS zamowienia
FROM olist_sellers_dataset s
JOIN olist_order_items_dataset oi ON s.seller_id   = oi.seller_id
JOIN olist_orders_dataset o       ON oi.order_id   = o.order_id
JOIN olist_customers_dataset c    ON o.customer_id = c.customer_id
WHERE o.order_status <> 'canceled'
GROUP BY relacja;

SELECT * FROM same_vs_other_state;

/* Większość pozycji zamówień (71 644, ok. 64%) jest wysyłana z innego stanu niż klient.
Średnia cena takich pozycji wynosi 129,61 BRL, a średni koszt dostawy 23,69 BRL.
Gdy sprzedawca i kupujący są z tego samego stanu, liczba pozycji wynosi 40 464 (ok. 36%),
ich średnia cena jest niższa (104,05 BRL), podobnie jak koszt dostawy (13,45 BRL).
W przeliczeniu na zamówienia: 63 094 (ok. 64%) ma co najmniej jedną pozycję z innego stanu,
a 35 358 (ok. 36%) z tego samego. Zamówienie z pozycjami obu rodzajów liczy się w obu grupach.
Liczba pozycji jest większa od liczby zamówień, bo jedno zamówienie może zawierać kilka pozycji
(różnych produktów lub kilka sztuk tego samego), a każda pozycja ma osobną cenę i koszt dostawy.
Średnio wychodzi ok. 1,14 pozycji na zamówienie w obu grupach.
*/

-- -- -- -- -- -- -- -- -- -- -- -- -- 2. Opinie -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --

-- Ile czasu zajmuje średnio wystawienie opinii i które mają opisy (od doręczenia zamówienia). 

CREATE OR REPLACE VIEW order_review AS
SELECT
  r.order_id,
  c.customer_state                                                        AS stan_klienta,
  r.review_score                                                          AS ocena,
  CASE WHEN NULLIF(r.review_comment_message, '') IS NOT NULL
       THEN 'z opisem' ELSE 'bez opisu' END                               AS opis,
  ROUND(TIMESTAMPDIFF(HOUR,  o.order_purchase_timestamp,
                      NULLIF(o.order_delivered_customer_date, ''))/24, 1) AS dni_dostawy,
  TIMESTAMPDIFF(HOUR, NULLIF(o.order_delivered_customer_date, ''),
                      r.review_answer_timestamp)                          AS godziny_opinii
FROM olist_order_reviews_dataset r
JOIN olist_orders_dataset o    ON o.order_id    = r.order_id
JOIN olist_customers_dataset c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered';

SELECT * FROM order_review ORDER BY godziny_opinii LIMIT 20;

SELECT COUNT(*) AS ujemne FROM order_review WHERE godziny_opinii < 0;

-- Średni czas dostawy (w dniach) oraz średni czas wystawienia opinii od dostarczenia zamówienia (w dniach).
SELECT  
    ocena,
    COUNT(*)                      AS liczba_opinii,
    ROUND(AVG(dni_dostawy), 1)    AS srednie_dni_dostawy,
    ROUND(AVG(godziny_opinii)/24, 1) AS srednie_dni_opinii
FROM order_review 
GROUP BY ocena
ORDER BY ocena;

-- Niskie opinie wiążą się z długim czasem dostawy. Im lepsza opinia, tym krótsza średnio dostawa. Prawdopodobnie przez wydłużony czas oczekiwania, opinie negatywne pojawiają się szybciej (często nawet przed dostarczeniem) - ujemne wartości mogą jednak drastycznie wpływać na średnią, zatem przeanalizowana zostanie zależność między oceną a czasem wystawienia opinii z uwzględnieniem samych wartości dodatnich.

SELECT ocena, ROUND(AVG(godziny_opinii)/24, 1) AS srednie_dni_opinii_bez_ujemnych
FROM order_review
WHERE godziny_opinii >= 0
GROUP BY ocena
ORDER BY ocena;
/*
Opinie wystawiane są średnio po 4,1 dnia od dostawy dla ocen 1, po 3,6 dnia dla ocen 5, a najszybciej (po 3,4 dnia) dla ocen 3. Różnice są niewielkie, więc nie widać wyraźnej zależności między oceną a czasem wystawienia opinii. (Obliczenia bez opinii wystawionych przed dostawą; średnia może być zawyżona przez nieliczne opinie wystawione po bardzo długim czasie.)
*/

-- Średnia ocena w zależności od tego, czy miała ona opis, czy nie.
SELECT opis, COUNT(*) AS opinie, ROUND(AVG(ocena), 1) AS srednia_ocena FROM order_review GROUP BY opis;

SELECT ocena,
       COUNT(*)                                          AS opinie,
       ROUND(100 * AVG(opis = 'z opisem'), 1)            AS z_opisem_proc
FROM order_review
GROUP BY ocena
ORDER BY ocena;


-- Średnia ocena bez opisu wynosi ok. 4,4, a z dodatkowym opisem ok. 3,8. Prawdopodobnie wpływa na to fakt, że przy negatywnych opiniach często podawany jest powód niezadowolenia (77,5% opinii z oceną 1 ma opis, a z oceną 5 ma zaledwie 35,8%).


-- -- -- -- -- -- -- -- -- -- -- -- -- 3. Sprzedawcy -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --

-- Którzy sprzedawcy sprzedają najwięcej i najszybciej?

-- Średnie czasy liczone po pozycjach zamówień.
CREATE OR REPLACE VIEW sellers_stats AS
SELECT s.seller_id                                                  AS id_sprzedawcy,
       s.seller_state                                               AS stan_sprzedawcy,
       COUNT(DISTINCT oi.order_id)                                  AS zamowienia,
       ROUND(SUM(oi.price), 2)                                      AS laczny_przychod,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, o.order_approved_at,
             NULLIF(o.order_delivered_carrier_date, '')) / 24), 2)  AS sredni_czas_przekazania_dni,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, o.order_delivered_carrier_date,
             NULLIF(o.order_delivered_customer_date, '')) / 24), 2) AS sredni_czas_transportu_dni,
       ROUND(SUM(oi.price) / COUNT(DISTINCT oi.order_id), 2)        AS sr_wartosc_zamowienia
FROM olist_sellers_dataset s
JOIN olist_order_items_dataset oi ON oi.seller_id = s.seller_id
JOIN olist_orders_dataset o       ON o.order_id   = oi.order_id
WHERE o.order_status <> 'canceled'
GROUP BY s.seller_id, s.seller_state;

-- Najwięcej zamówień
SELECT * FROM sellers_stats ORDER BY zamowienia DESC LIMIT 10;

-- Największy przychód (cena pozycji, bez kosztów dostawy; to przychód, a nie zysk)
SELECT * FROM sellers_stats ORDER BY laczny_przychod DESC LIMIT 10;

-- Najszybciej przekazują paczkę kurierowi (od zatwierdzenia płatności do przekazania kurierowi),
-- tylko sprzedawcy z min. 100 zamówieniami, żeby ograniczyć wpływ małych prób
SELECT * FROM sellers_stats
WHERE zamowienia >= 100 AND sredni_czas_przekazania_dni >= 0
ORDER BY sredni_czas_przekazania_dni, zamowienia DESC
LIMIT 10;

-- Najszybszy transport (od przekazania kurierowi do doręczenia klientowi), min. 100 zamówień
SELECT * FROM sellers_stats
WHERE zamowienia >= 100 AND sredni_czas_transportu_dni >= 0
ORDER BY sredni_czas_transportu_dni
LIMIT 10;

SELECT ROUND(SUM(oi.price) / COUNT(DISTINCT oi.order_id), 2) AS srednia_wartosc_zamowienia
FROM olist_order_items_dataset oi
JOIN olist_orders_dataset o ON o.order_id = oi.order_id
WHERE o.order_status <> 'canceled';

-- Najwięcej zamówień mają sprzedawcy ze stanu SP (spośród 10 pozycji nie ma żadnego spoza SP, a wszyscy mają ponad 1000 zamówień). Wiąże się to również z największymi przychodami, choć w rankingu przychodów drugie miejsce zajmuje sprzedawca z BA, który ma "zaledwie" 358 zamówień - sprzedaje drogie przedmioty (średnio 622,28 BRL, przy średniej 137,43 BRL dla wszystkich zamówień), co sprzyja przychodowi. Wśród sprzedawców, którzy najszybciej przekazują paczkę kurierowi dominują sprzedawcy z SP z udziałem sprzedawców z MG (filtrujemy po sprzedawcach z min. 100 zamówieniami). 7 z top 10 sprzedawców z najszybszym transportem (z minimum 100 zamówieniami) stanowią sprzedawcy z SP. Sprzedawcy z Sao Paulo dominują zatem we wszystkich rankingach. SP to jednocześnie stan z największą liczbą sprzedawców, więc sama obecność w top 10 nie dowodzi, że są lepsi. Krótsza trasa do klientów może tłumaczyć szybki transport.

-- -- -- -- -- -- -- -- -- -- -- -- -- 4. Kategorie -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --

-- Top 5 najpopularniejszych kategorii w zależności od stanu.

CREATE OR REPLACE VIEW top5_kategorie_stan AS
SELECT *
FROM (
  SELECT c.customer_state                                          AS stan,
         COALESCE(t.product_category_name_english,
                  p.product_category_name, 'brak kategorii')       AS kategoria,
         COUNT(DISTINCT oi.order_id)                               AS zamowienia,
         ROUND(SUM(oi.price), 2)                                   AS przychod,
         ROW_NUMBER() OVER (PARTITION BY c.customer_state
                            ORDER BY COUNT(DISTINCT oi.order_id) DESC,
                                     SUM(oi.price) DESC)           AS rn
  FROM olist_order_items_dataset oi
  JOIN olist_orders_dataset o      ON o.order_id = oi.order_id
  JOIN olist_customers_dataset c   ON c.customer_id = o.customer_id
  LEFT JOIN olist_products_dataset p ON p.product_id = oi.product_id
  LEFT JOIN product_category_name_translation t
         ON t.product_category_name = p.product_category_name
  WHERE o.order_status <> 'canceled'
  GROUP BY c.customer_state, kategoria
) x
WHERE rn <= 5;

SELECT * FROM top5_kategorie_stan ORDER BY stan, rn;

SELECT kategoria, COUNT(*) AS w_ilu_stanach_top5
FROM top5_kategorie_stan
GROUP BY kategoria
ORDER BY w_ilu_stanach_top5 DESC;

-- W rankingach top 5 kategorii wg liczby zamówień wśród 27 stanów najczęściej pojawia się health_beauty (27 wystąpień), sports_leisure (26 wystąpień) oraz computers_accessories (24 wystąpienia). Popularne kategorie są więc podobne w całym kraju.


-- -- -- -- -- -- -- -- -- -- -- -- 5. Czas dostawy  -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- -- --

-- Czas dostawy w zależności od stanu klienta
CREATE OR REPLACE VIEW delivery_by_state AS
SELECT c.customer_state                                                          AS stan_klienta,
       COUNT(*)                                                                  AS zamowienia,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, o.order_approved_at,
             NULLIF(o.order_delivered_carrier_date, '')) / 24), 1)               AS sredni_czas_przekazania_dni,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, o.order_delivered_carrier_date,
             NULLIF(o.order_delivered_customer_date, '')) / 24), 1)              AS sredni_czas_transportu_dni,
       ROUND(AVG(TIMESTAMPDIFF(HOUR, o.order_purchase_timestamp,
             NULLIF(o.order_delivered_customer_date, '')) / 24), 1)              AS sredni_czas_calkowity_dni
FROM olist_orders_dataset o
JOIN olist_customers_dataset c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state;

SELECT * FROM delivery_by_state ORDER BY sredni_czas_calkowity_dni;

-- Średnia krajowa do porównania
SELECT ROUND(AVG(TIMESTAMPDIFF(HOUR, o.order_purchase_timestamp,
             NULLIF(o.order_delivered_customer_date, '')) / 24), 1) AS srednia_krajowa_dni
FROM olist_orders_dataset o
WHERE o.order_status = 'delivered';

-- Mierzony jest czas od złożenia zamówienia do doręczenia (tylko dostarczone zamówienia).
-- Najszybciej zamówienia docierają do stanu SP (średnio ok. 8,7 dnia, 40501 zamówień),
-- najdłużej do RR (średnio ok. 29,4 dnia, tylko 41 zamówień, więc wynik jest mniej wiarygodny).
-- Średnia krajowa wynosi 12,5 dnia.