# Rešenja zadataka

## Zadatak 1 — Predstavljanje KNF formule i vrednost literala

Na prethodnom času predstavljali smo iskazne formule pomoću posebnog algebarskog tipa. Sada implementiramo SAT rešavač koji na ulazu dobija formulu već zapisanu u konjunktivnoj normalnoj formi (KNF), pa nam nije potrebno da čuvamo njeno kompletno sintaksno stablo.

KNF je konjunkcija klauza, a svaka klauza je disjunkcija literala. Literal je iskazno slovo ili njegova negacija. Na primer:

```text
(p1 \/ ~p2) /\ (p2 \/ p3) /\ (~p1)
```

U programu literale predstavljamo celim brojevima: `1` je `p1`, a `-1` je `~p1`. Broj `0` nije literal, već se koristi kao oznaka kraja klauze u DIMACS formatu. Zato prethodnu formulu možemo predstaviti kao `[[1, -2], [2, 3], [-1]]`.

```haskell
type Atom = Int
type Literal = Int
type Clause = [Literal]
type CNF = [Clause]
type Valuation = Map.Map Atom Bool
```

`Atom` je indeks iskaznog slova, `Clause` je lista literala, a `CNF` je lista klauza. Valuaciju predstavljamo mapom koja indeksu iskaznog slova pridružuje vrednost `True` ili `False`.

Za razliku od potpunih valuacija sa prethodnih vežbi, u DPLL algoritmu radimo sa **parcijalnim valuacijama** u kojima neka iskazna slova još nemaju dodeljenu vrednost. Zato funkcija `literalValue` vraća `Maybe Bool`:

```haskell
literalValue :: Valuation -> Literal -> Maybe Bool
literalValue v l = case Map.lookup (abs l) v of
    Nothing -> Nothing
    Just val -> if l > 0 then Just val else Just (not val)
```

Funkcija najpre traži vrednost iskaznog slova `abs l`, jer pozitivni i negativni literal odgovaraju istom slovu. Ako promenljiva nije dodeljena, vraća `Nothing`. Ako jeste, vrednost pozitivnog literala jednaka je vrednosti promenljive, dok je vrednost negativnog literala suprotna.

Na primer, za `v = Map.fromList [(1, True), (2, False)]` dobijamo:

```text
literalValue v 1     = Just True
literalValue v (-1)  = Just False
literalValue v (-2)  = Just True
literalValue v 3     = Nothing
```

Važno je razlikovati `Nothing` od `Just False`: prvo znači da vrednost još nije poznata, a drugo da je literal sigurno netačan.

## Zadatak 2 — Zadovoljenost klauza i konflikti

### a) Provera zadovoljenosti klauze

Klauza je disjunkcija literala. Zbog toga je zadovoljena čim je **bar jedan njen literal tačan**, bez obzira na vrednosti ostalih literala.

```haskell
clauseSatisfied :: Valuation -> Clause -> Bool
clauseSatisfied v c = any (== Just True) litValues
    where
        litValues = map (literalValue v) c
```

Pomoću `map` određujemo vrednost svakog literala, a `any` proverava da li se među rezultatima nalazi `Just True`.

Na primer, klauza `[1, -2, 3]` je zadovoljena ako je `p1 = True`, čak i kada `p3` još nema dodeljenu vrednost. Ako nijedan literal nije poznato tačan, funkcija vraća `False`. To **ne mora** značiti da je klauza u konfliktu pošto neki njeni literali mogu još biti nedodeljeni.

### b) Provera konflikta u klauzi

Konflikt nastaje kada su **svi literali klauze netačni**. Tada se klauza više ne može zadovoljiti proširivanjem trenutne valuacije.

```haskell
clauseConflict :: Valuation -> Clause -> Bool
clauseConflict v c = all (== Just False) litValues
    where
        litValues = map (literalValue v) c
```

Za razliku od prethodne funkcije, ovde koristimo `all`, jer svaki literal mora biti `Just False`.

Na primer, za klauzu `[1, -2]` i valuaciju `p1 = False`, `p2 = True` oba literala su netačna i postoji konflikt. Ako je `p2` nedodeljeno, konflikta još nema. Prazna klauza `[]` je uvek u konfliktu, jer ne sadrži nijedan literal koji bi mogao da je zadovolji; u Haskell-u `all` nad praznom listom vraća `True`.

### c) Provera konflikta u celoj formuli

KNF je konjunkcija klauza. Dovoljno je da **jedna klauza bude u konfliktu** pa da trenutna parcijalna valuacija ne može da se proširi do rešenja.

```haskell
hasConflict :: Valuation -> CNF -> Bool
hasConflict v cnf = any (== True) clauses
    where
        clauses = map (clauseConflict v) cnf
```

Funkcija `map` pravi listu rezultata `clauseConflict` za sve klauze, a `any` proverava da li je bar jedan rezultat `True`.

Ove provere su osnova za **odsecanje grana pretrage**: čim se utvrdi konflikt, DPLL ne mora da razmatra preostale dodele u toj grani.

## Zadatak 3 — Jedinični literali i proširivanje valuacije

### a) Prepoznavanje jediničnog literala

Posmatrajmo klauzu:

```text
(p1 \/ ~p2 \/ p3)
```

Ako su `p1 = False` i `p2 = True`, prva dva literala su netačna. Da bi klauza bila zadovoljena, **mora** važiti `p3 = True`. Takav preostali nedodeljeni literal nazivamo *jediničnim literalom* u odnosu na trenutnu parcijalnu valuaciju.

Preciznije, klauza je jedinična kada nije već zadovoljena, ima tačno jedan nedodeljeni literal, a svi ostali su netačni.

```haskell
unitLiteral :: Valuation -> Clause -> Maybe Literal
unitLiteral v c
    | clauseSatisfied v c = Nothing
    | otherwise = case unassignedLiterals of
        [literal] -> Just literal
        _ -> Nothing
    where
        unassignedLiterals = [l | l <- c, literalValue v l == Nothing]
```

Najpre se proverava da klauza nije već zadovoljena. Zatim list comprehension izdvaja nedodeljene literale. Ako lista ima tačno jedan element (`[literal]`), taj literal mora postati tačan, pa ga vraćamo kao `Just literal`. U ostalim slučajevima dobijamo `Nothing`.

**Primer:** za `c = [1, -2, 3]` i `v = Map.fromList [(1, False), (2, True)]` rezultat je `Just 3`. Za `v = Map.fromList [(1, True)]` rezultat je `Nothing`, jer je klauza već zadovoljena.

### b) Pronalaženje jediničnog literala u formuli

```haskell
findUnitLiteral :: Valuation -> CNF -> Maybe Literal
findUnitLiteral v [] = Nothing
findUnitLiteral v (c:cs) = case unitLiteral v c of
    Just literal -> Just literal
    Nothing -> findUnitLiteral v cs
```

Funkcija redom prolazi kroz klauze i vraća prvi pronađeni jedinični literal. Ako ga nema ni u jednoj klauzi, vraća `Nothing`. Nije neophodno odjednom pronaći sve jedinične literale: nakon dodeljivanja vrednosti jednom od njih, pretraga se može ponoviti jer se time mogu pojaviti novi jedinični literali. Ovaj postupak naziva se **jedinična propagacija** (*unit propagation*). 

### c) Dodeljivanje vrednosti literalu

```haskell
assignLiteral :: Literal -> Valuation -> Valuation
assignLiteral l v = Map.insert (abs l) (l > 0) v
```

Ako je `l` pozitivan, promenljivoj `abs l` dodeljuje se `True`, a ako je negativan, dodeljuje se `False`. Na primer, `assignLiteral (-3) v` dodaje dodelu `p3 = False`.

`Map.insert` može i da zameni prethodno dodeljenu vrednost. U samom DPLL postupku pozivamo ovu funkciju za jedinični literal čija promenljiva još nije dodeljena, pa tu ne dolazi do takvog prepisivanja.

## Zadatak 4 — Čisti literali

Literal je **čist** ako se odgovarajuće iskazno slovo u formuli pojavljuje samo u jednom polaritetu: ili uvek pozitivno ili uvek negativno.

Na primer, u formuli:

```text
(p1 \/ ~p2) /\ (p1 \/ p3) /\ (~p2 \/ ~p3)
```

čisti literali su `p1` i `~p2`. Promenljiva `p3` pojavljuje se i pozitivno i negativno, pa nijedan njen literal nije čist.

Ako čistom literalu dodelimo vrednost `True`, zadovoljavamo sve klauze u kojima se on pojavljuje, a ne možemo time pokvariti neku klauzu koja sadrži suprotni literal, jer takav literal ne postoji. Zato je **za ispitivanje zadovoljivosti** bezbedno unapred dodeliti vrednost svim čistim literalima.

```haskell
pureLiterals :: CNF -> [Literal]
pureLiterals cnf = sortOn abs $
    Set.toList pureTrueLiterals ++ map negate (Set.toList pureFalseLiterals)
    where
        trueLiterals = Set.fromList [l | c <- cnf, l <- c, l > 0]
        falseLiterals = Set.fromList [abs l | c <- cnf, l <- c, l < 0]

        pureTrueLiterals = Set.difference trueLiterals falseLiterals
        pureFalseLiterals = Set.difference falseLiterals trueLiterals
```

Prvo pravimo dva skupa indeksa: `trueLiterals` sadrži promenljive koje se pojavljuju pozitivno, a `falseLiterals` one koje se pojavljuju negativno (zato se koristi `abs`). Razlika skupova uklanja promenljive koje se pojavljuju u oba polariteta.

- `pureTrueLiterals` sadrži iskazna slova koja se pojavljuju samo pozitivno.
- `pureFalseLiterals` sadrži iskazna slova koja se pojavljuju samo negativno; pomoću `map negate` pretvaramo ih u negativne literale.

Na kraju `sortOn abs` sortira rezultat po indeksu iskaznog slova. Pošto koristimo `Set`, ponovljena pojavljivanja istog literala ne dovode do ponavljanja u rezultatu.

Čisti literali određuju se **jednom, na početku pretrage**, što je dovoljno za korektnost algoritma. Moguće je tražiti nove čiste literale i tokom pretrage, ali se ispostavlja da to često vodi lošijim performansama.

## Zadatak 5 — DPLL algoritam

**DPLL (Davis–Putnam–Logemann–Loveland)** je algoritam za proveru zadovoljivosti KNF formula. Za razliku od prostog isprobavanja svih potpunih valuacija, on gradi parcijalnu valuaciju i koristi pravila rezonovanja (**pure literals**, **unit propagation**) kako bi izbegao nepotrebnu pretragu.

U našem rešenju postupak se sastoji od sledećih ključna koraka:

1. Početno dodeljivanje vrednosti čistim literalima.
2. Provera da li je neka klauza već u konfliktu.
3. Jedinična propagacija, sve dok postoje jedinični literali.
4. Grananje po nedodeljenoj promenljivoj i vraćanje na drugu granu ako prva ne uspe.

### a) Izbor sledećeg iskaznog slova

```haskell
nextAtom :: Int -> Valuation -> Maybe Atom
nextAtom n v = find (\atom -> Map.lookup atom v == Nothing) [1..n]
```

Funkcija `find` prolazi kroz indekse `1, 2, ..., n` i pronalazi prvi koji ne postoji u mapi valuacije. Ako su sva slova dodeljena, vraća `Nothing`. Ovakav izbor je jednostavna, fiksna strategija grananja; savremeni SAT rešavači koriste znatno složenije heuristike.

### b) Implementacija DPLL-a

```haskell
solve :: CNF -> Int -> Maybe Valuation
solve cnf atomCount = dpll initValuation
    where
        initValuation = foldr assignLiteral Map.empty (pureLiterals cnf)

        dpll valuation
            | hasConflict valuation cnf = Nothing
            | Just literal <- findUnitLiteral valuation cnf =
                dpll (assignLiteral literal valuation)
            | Just atom <- nextAtom atomCount valuation =
                case dpll (Map.insert atom True valuation) of
                    Just solution -> Just solution
                    Nothing -> dpll (Map.insert atom False valuation)
            | otherwise = Just valuation
```

Početna valuacija nastaje primenom `assignLiteral` na sve čiste literale. `foldr` polazi od prazne mape `Map.empty` i dodaje jednu po jednu dodelu.

U rekurzivnoj funkciji `dpll` redosled uslova je važan:

**1. Konflikt.** Ako `hasConflict valuation cnf` vrati `True`, trenutna grana ne može dovesti do rešenja i vraća se `Nothing`.

**2. Jedinična propagacija.** Ako `findUnitLiteral` pronađe literal, njegova vrednost je iznuđena. Dodeljujemo je i ponovo pozivamo `dpll`. Tako se propagacija nastavlja dok više nema jediničnih literala ili dok se ne otkrije konflikt.

**3. Grananje.** Ako nema konflikta ni jediničnih literala, `nextAtom` bira nedodeljenu promenljivu. Najpre se pretpostavlja da je `True`. Ako ta grana pronađe rešenje, vraćamo ga. Ako vrati `Nothing`, pokušavamo istu promenljivu sa vrednošću `False`.

**4. Završetak.** Ako nema konflikta, jediničnih literala ni nedodeljenih promenljivih, dobijena potpuna valuacija zadovoljava formulu, pa je vraćamo kao `Just valuation`.

## Zadatak 6 — Čitanje formule u DIMACS formatu

SAT rešavači najčešće dobijaju formule u **DIMACS CNF** formatu. Na početku se navodi zaglavlje `p cnf n m`, gde je `n` broj iskaznih slova, a `m` broj klauza. Svaka klauza sastoji se od celih brojeva i završava se nulom. Linije koje počinju slovom `c` predstavljaju komentare.

Na primer:

```dimacs
c Primer DIMACS formule
p cnf 3 2
1 -2 0
2 3 0
```

predstavlja formulu `(p1 \/ ~p2) /\ (p2 \/ p3)`.

### a) Razdvajanje klauza

```haskell
splitClauses :: [Literal] -> CNF
splitClauses [] = []
splitClauses literals = clause : splitClauses afterClause
    where
        clause = takeWhile (/= 0) literals
        afterClause = drop 1 $ dropWhile (/= 0) literals
```

`takeWhile (/= 0)` uzima sve literale do prve nule i od njih formira klauzu. `dropWhile (/= 0)` dolazi do prve nule, a `drop 1` preskače samu nulu. Zatim se isti postupak rekurzivno ponavlja za ostatak ulaza.

Primer:

```haskell
splitClauses [1, -2, 0, 2, 3, 0]
-- [[1, -2], [2, 3]]
```

Ako dve nule slede jedna za drugom, između njih nastaje prazna klauza `[]`, što je važno jer prazna klauza znači nezadovoljivost.

### b) Parsiranje DIMACS datoteke

```haskell
parseDimacs :: String -> (Int, CNF)
parseDimacs input = (atomCount, splitClauses (map read literals))
    where
        relevantLines = [words line | line <- lines input
                                    , head (words line) /= "c"
                                    , not (null (words line))]

        header = head [tokens | tokens <- relevantLines, head tokens == "p"]
        atomCount = read (header !! 2)

        literals = concat [tokens | tokens <- relevantLines, head tokens /= "p"]
```

Funkcija `lines` deli tekst na redove, a `words` deli svaki red na tokene. Izbacujemo komentare koji počinju slovom `c`, nalazimo zaglavlje koje počinje slovom `p` i čitamo broj iskaznih slova sa pozicije `2` (indeksiranje počinje od nule). Preostale tokene spajamo funkcijom `concat`, pretvaramo ih u brojeve pomoću `read`, pa listu razdvajamo na klauze funkcijom `splitClauses`.

Za gornji primer dobijamo:

```haskell
(3, [[1, -2], [2, 3]])
```

## Zadatak 7 — Ispis rezultata i pokretanje rešavača

### a) Formatiranje rezultata

```haskell
formatSolution :: Maybe Valuation -> String
formatSolution Nothing = "UNSAT\n"
formatSolution (Just solution) = "SAT\n" ++ unwords (map show literals) ++ " 0\n"
    where
        literals = [if val then atom else negate atom
                   | (atom, val) <- Map.toList solution]
```

Ako `solve` vrati `Nothing`, formula je nezadovoljiva i ispisujemo `UNSAT`. Ako vrati `Just solution`, formiramo listu celih brojeva: pozitivan broj predstavlja slovo sa vrednošću `True`, a negativan broj slovo sa vrednošću `False`. `map show` pretvara brojeve u tekst, a `unwords` ih spaja razmacima. Na kraju se dodaje nula, u skladu sa uobičajenim DIMACS zapisom modela.

Na primer, za `Map.fromList [(1, True), (2, False)]` rezultat je:

```text
SAT
1 -2 0
```

### b) Upis u datoteku

```haskell
writeSolution :: FilePath -> Maybe Valuation -> IO ()
writeSolution path solution = writeFile path (formatSolution solution)
```

`formatSolution` priprema tekst, a `writeFile` ga upisuje na zadatu putanju. Tip `IO ()` označava da funkcija obavlja ulazno-izlaznu operaciju.

### c) Povezivanje programa

```haskell
main = do
    arguments <- getArgs
    case arguments of
        [filePath] -> do
            input <- readFile filePath
            let (atomCount, cnf) = parseDimacs input
            writeSolution "model.out" (solve cnf atomCount)
        _ -> putStrLn "Usage: ./solver filePath"
```

Funkcija `getArgs` čita argumente komandne linije. Ako je naveden tačno jedan argument, tumačimo ga kao putanju do DIMACS datoteke, učitavamo njen sadržaj, parsiramo ga, pozivamo `solve` i upisujemo rezultat u `model.out`. Ako broj argumenata nije odgovarajući, prikazujemo uputstvo za korišćenje.


**Napomena:** ovaj rešavač je napisan u svrhe nastave. Ne koristi napredne tehnike savremenih SAT rešavača, kao što su učenje konfliktnih klauza (CDCL), *watched literals* ili napredne heuristike grananja. U poređenju sa modernim SAT rešavačima prirodno je da ima dosta lošije performanse, što se može proveriti rešavanjem instance `tesko.cnf`. Ipak, za vežbu možete pokušati da optimizujete naš rešavač i testirate koliko se vreme rešavanja smanjilo u odnosu na implementaciju sa vežbi.
