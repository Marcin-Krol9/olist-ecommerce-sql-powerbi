# Analiza sprzedaży e-commerce Olist (SQL + Power BI)

Projekt portfolio: analiza brazylijskiego sklepu internetowego Olist na publicznym zbiorze danych z Kaggle (9 plików CSV). Dane zaimportowałem do MariaDB, analizę przygotowałem w SQL (widoki), a wyniki przedstawiłem w raporcie Power BI.

**Dane:** [Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
**Narzędzia:** MariaDB (Navicat), SQL (widoki, CTE, funkcje okna), Power BI Desktop (DAX)

## Zawartość repozytorium

| Folder | Zawartość |
|---|---|
| `sql/` | skrypt SQL z widokami i komentarzami z wnioskami |
| `powerbi/` | raport `olist_analysis.pbix` (pięć stron) |
| `images/` | zrzuty ekranu stron raportu |

## Pytania i wnioski

Wartości w BRL. „Przychód" oznacza sumę cen pozycji (bez kosztów dostawy), a nie zysk. Zamówienia anulowane są wykluczone, o ile nie zaznaczono inaczej.

### 1. Pareto: które stany i miasta generują większość sprzedaży?

![Pareto](images/01_pareto.png)

- 7 stanów klientów (SP, RJ, MG, RS, PR, SC, BA) odpowiada za **81,47%** wartości zamówień, a 3 stany sprzedawców (SP, PR, MG) za **81,11%**.
- 80% wartości zamówień generują klienci z **377 miast** i sprzedawcy z **74 miast**. Trzy największe miasta klientów (São Paulo, Rio de Janeiro, Belo Horizonte) dają łącznie ok. 24%.
- Sprzedaż jest bardziej skoncentrowana po stronie sprzedawców (SP ok. 64% wartości) niż kupujących (SP ok. 38%). Zgadza się to z tym, że ok. 64% zamówień ma co najmniej jedną pozycję wysłaną z innego stanu niż klient. Dostawa z innego stanu jest też droższa (średni koszt 23,69 BRL wobec 13,45 BRL w obrębie jednego stanu).

### 2. Opinie: kiedy klienci je wystawiają i które mają opis?

![Opinie](images/02_opinie.png)

- Im niższa ocena, tym częściej klient pisze opis: opis ma **77,5%** opinii z oceną 1 i **35,8%** z oceną 5. Średnia ocena opinii bez opisu to 4,42, a z opisem 3,77.
- Niskie oceny wiążą się z długą dostawą: klienci z oceną 1 czekali średnio ok. 21 dni, z oceną 5 ok. 10 dni (średnia ogółem 12,06 dnia).
- **4,95%** opinii zostało wystawionych przed dostarczeniem zamówienia. Po ich wykluczeniu czas wystawienia opinii jest podobny dla wszystkich ocen (3,4 do 4,1 dnia), więc ocena nie wpływa wyraźnie na to, jak szybko klient ją zostawia.

### 3. Sprzedawcy: kto sprzedaje najwięcej i najszybciej?

![Sprzedawcy](images/03_sprzedawcy.png)

- Wszystkich 10 sprzedawców z największą liczbą zamówień jest z São Paulo (każdy ma ponad 1000 zamówień). W rankingu przychodu 9 z 10 jest z SP, a drugie miejsce zajmuje sprzedawca z BA (223 tys. BRL przy zaledwie 358 zamówieniach, bo średnia wartość jego zamówienia to 622,28 BRL wobec 137,43 BRL w całym zbiorze).
- Najszybciej przekazują paczkę kurierowi sprzedawcy z SP i MG (sprzedawcy z min. 100 zamówieniami, najlepszy średnio ok. 0,9 dnia). W top 10 najszybszego transportu (również min. 100 zamówień) jest 7 sprzedawców z SP, 2 z RS i 1 z MG.
- SP dominuje, bo to największy rynek sprzedawców (ok. 60% sprzedawców) i kupujących, więc przesyłki mają krótką trasę. Przychód nie jest jednak skupiony u kilku gigantów: 10 największych sprzedawców daje 13,2% całości.

### 4. Kategorie: co kupują klienci w poszczególnych stanach?

![Kategorie](images/04_kategorie.png)

- W rankingach top 5 kategorii według liczby zamówień w 27 stanach najczęściej pojawiają się `health_beauty` (27 stanów), `sports_leisure` (26) i `computers_accessories` (24).
- Popularne kategorie są podobne w całym kraju, a różnice między stanami dotyczą głównie końcówki rankingu.

### 5. Czas i koszt dostawy według stanu

![Dostawa](images/05_dostawa.png)

- Średni czas od złożenia zamówienia do doręczenia to **12,5 dnia**. Najszybciej zamówienia docierają do SP (8,7 dnia), najwolniej do stanów północy (AM, AP, RR). W RR średnia to 29,4 dnia, ale przy tylko 41 zamówieniach.
- Czas przekazania paczki kurierowi jest podobny we wszystkich stanach (ok. 3 dni), więc różnice w czasie dostawy wynikają niemal wyłącznie z transportu.
- Stany z dłuższym czasem dostawy mają też wyższy średni koszt wysyłki (SP 17,4 BRL, PB 48,3 BRL; stany z min. 100 zamówień). To korelacja, najprawdopodobniej związana z odległością od sprzedawców.

## Uwagi metodologiczne

- Liczba pozycji zamówień: 112 650; udziały procentowe w analizach Pareto sumują się do 100%.
- Zamówienia anulowane są wykluczone ze sprzedaży. Czas dostawy liczony jest tylko dla zamówień ze statusem `delivered` (96,48 tys.), dlatego ta liczba różni się od liczby zamówień na stronie o kategoriach (98,21 tys.).
- ID sprzedawców w zbiorze to 32-znakowe skróty, bez nazw. Rankingi szybkości sprzedawców mają próg 100 zamówień, żeby ograniczyć wpływ małych prób.
- Wyniki dla małych stanów (np. RR) opierają się na niewielu zamówieniach i są mniej wiarygodne.
- Czyszczenie nazw miast w tabeli geolokalizacji (usuwanie znaków diakrytycznych) zostało wykonane, ale ostateczna analiza korzysta z nazw miast z tabel klientów i sprzedawców, które nie wymagały poprawek.

## Jak uruchomić

1. Zaimportuj 9 plików CSV do MariaDB (nazwy tabel jak w pliku SQL).
2. Uruchom `sql/olist_analysis.sql` (indeksy, potem widoki).
3. Otwórz `powerbi/olist_analysis.pbix` w Power BI Desktop (Windows) i połącz ze swoją bazą (źródło: MySQL/MariaDB, tryb Import).
