# Rešenja zadataka

## Zadatak 1 – Predstavljanje termova i formula

### a) Predstavljanje termova

U logici prvog reda term može biti promenljiva, konstanta ili složen izraz nastao primenom funkcije na druge termove. Konstante možemo posmatrati kao funkcijske simbole arnosti nula.

Zbog toga koristimo algebarski tip:

```haskell
data Term =
      Variable String
    | Function String [Term]
    deriving (Eq)
```

Konstruktor `Variable` čuva ime promenljive, a `Function` ime funkcijskog simbola i listu njegovih argumenata. Lista može biti prazna, tako da se, na primer, konstanta `a` predstavlja kao `Function "a" []`.

Term `f(x, g(a))` predstavljamo na sledeći način:

```haskell
Function "f"
    [ Variable "x"
    , Function "g" [Function "a" []]
    ]
```

Predstavljanje je rekurzivno: argument funkcije može biti proizvoljan term, uključujući ponovnu primenu funkcijskog simbola.

### b) Predstavljanje formula

Atom se sastoji od relacijskog simbola i liste termova na koje se on primenjuje. Od atoma i logičkih konstanti gradimo složenije formule pomoću logičkih veznika i kvantifikatora.

```haskell
data Formula =
      TRUE
    | FALSE
    | Atom String [Term]
    | Not Formula
    | And Formula Formula
    | Or Formula Formula
    | Imp Formula Formula
    | Iff Formula Formula
    | Forall String Formula
    | Exists String Formula
```

Za razliku od iskazne logike, ovde konstruktor `Atom` ne čuva samo indeks iskaznog slova, već ime relacijskog simbola i njegove argumente. Kvantifikatori `Forall` i `Exists` dodatno čuvaju ime promenljive koju vezuju i formulu na koju se odnose.

Na primer, formulu `∀x (P(x) → Q(f(x)))`, zapisujemo kao:

```haskell
Forall "x"
    (Imp
        (Atom "P" [Variable "x"])
        (Atom "Q" [Function "f" [Variable "x"]]))
```

### c) Ispis termova i formula

Pomoćna funkcija `commaSeparated` spaja listu stringova uz separator `", "`:

```haskell
commaSeparated :: [String] -> String
commaSeparated [] = ""
commaSeparated [value] = value
commaSeparated (val : vals) = val ++ ", " ++ commaSeparated vals
```

Razlikujemo praznu listu, listu od jednog elementa i listu sa više elemenata. Poseban slučaj za jedan element sprečava dodavanje zareza na kraj ispisa.

U instanci `Show Term`, promenljivu ispisujemo kao njeno ime, konstantu kao funkcijski simbol bez zagrada, a složeni term kao ime funkcije praćeno argumentima u zagradama:

```haskell
instance Show Term where
    show (Variable name) = name
    show (Function symbol []) = symbol
    show (Function symbol args) =
        symbol ++ "(" ++ commaSeparated (map show args) ++ ")"
```

`map show args` pretvara sve argumente u tekstualni oblik, a `commaSeparated` ih povezuje. Tako prethodno definisani term dobijamo u obliku `f(x, g(a))`.

Instanca `Show Formula` prati strukturu formule. Na primer:

```haskell
show (Atom symbol args) =
    symbol ++ "(" ++ commaSeparated (map show args) ++ ")"
show (Imp f g) = "(" ++ show f ++ " -> " ++ show g ++ ")"
show (Forall var f) = "A" ++ var ++ ". " ++ show f
show (Exists var f) = "E" ++ var ++ ". " ++ show f
```

Za prethodni primer rezultat je `Ax. (P(x) -> Q(f(x)))`.

## Zadatak 2 – Signatura i struktura

Da bismo utvrdili da li je formula pravilno formirana i šta znači, razlikujemo **signaturu** i **strukturu (interpretaciju)**.

Signatura navodi koji funkcijski i relacijski simboli postoje i koliko argumenata svaki prima. Na primer, za jezik sa konstantama `0` i `1`, sabiranjem `+` i relacijom `even` arnosti su redom `0`, `0`, `2` i `1`.

```haskell
data Signature = Signature
    { functionArities :: Map String Int
    , relationArities :: Map String Int
    }
```

Koristimo dve mape zato što funkcijski i relacijski simboli imaju različite uloge: funkcija vraća element domena, dok relacija vraća istinitosnu vrednost.

Struktura određuje **konkretno značenje** tih simbola nad nekim nepraznim domenom. U rešenju je pretpostavljeno da su elementi domena celi brojevi:

```haskell
type Domain = Set Int
type DomainFunction = [Int] -> Int
type DomainRelation = [Int] -> Bool

data LStructure = LStructure
    { signature :: Signature
    , domain :: Domain
    , functions :: Map String DomainFunction
    , relations :: Map String DomainRelation
    }
```

Na primer, u strukturi sa domenom `{0,1,2,3}` simbol `+` možemo tumačiti kao sabiranje po modulu 4. Tada izraz `3 + 2` ima vrednost `1`, iako isti simbol u drugoj strukturi može imati drugačije značenje.

I funkcije i relacije su predstavljene Haskell funkcijama. Kako su argumenti predstavljeni listom, to nam omogućava da podržimo simbole različitih arnosti. 

Na kraju, **valuacija** pridružuje slobodnim promenljivama vrednosti iz domena:

```haskell
type Valuation = Map String Int
```


## Zadatak 3 – Provera usklađenosti sa signaturom

### a) Provera termova

Funkcija `checkTermSignature` proverava da li su svi funkcijski simboli terma deklarisani u signaturi sa ispravnom arnošću:

```haskell
checkTermSignature :: Term -> Signature -> Bool
checkTermSignature (Variable _) _ = True
checkTermSignature (Function symbol args) signature =
    Map.lookup symbol (functionArities signature) == Just (length args)
    && all (\term -> checkTermSignature term signature) args
```

Promenljiva je ispravan term nezavisno od signature. Za primenu funkcije proveravamo dva uslova:

1. `Map.lookup` mora pronaći simbol i njegova deklarisana arnost mora biti jednaka broju argumenata (`length args`).
2. **Svaki argument** mora biti ispravno formiran term, što proveravamo rekurzivnim pozivima preko `all`.

Na primer, ako signatura sadrži `f/2`, term `f(x, a)` može biti ispravan, ali `f(x)` nije. Dodatno, i konstanta `a` mora biti deklarisana kao funkcijski simbol arnosti nula.

### b) Provera formula

Funkcija `checkSignature` obilazi strukturu formule. Za atom proverava arnost relacijskog simbola i uspravnost svih termova koji se pojavljuju kao argumenti:

```haskell
checkSignature (Atom symbol args) signature =
    Map.lookup symbol (relationArities signature) == Just (length args)
    && all (\term -> checkTermSignature term signature) args
```

Za negaciju proveravamo njenu podformulu, a za binarne veznike obe podformule. Kod kvantifikatora proveravamo telo formule:

```haskell
checkSignature (Forall var f) signature = checkSignature f signature
checkSignature (Exists var f) signature = checkSignature f signature
```

Ime vezane promenljive nije deo signature, pa nije potrebna dodatna provera njegove arnosti. Bitno je napomenuti da ova funkcija proverava sintaksnu ispravnost formule, ali ne i da li je formula tačna u nekoj strukturi.

## Zadatak 4 – Interpretacija termova i formula

### a) Interpretacija termova

Vrednost terma zavisi od strukture i valuacije. Promenljive dobijaju vrednosti iz valuacije, dok se kod složenih termova najpre izračunavaju vrednosti argumenata, pa se na njih primenjuje odgovarajuća funkcija iz strukture.

```haskell
evaluateTerm :: Term -> LStructure -> Valuation -> Int
evaluateTerm (Variable name) structure valuation =
    fromMaybe
        (error "Variable not in valuation")
        (Map.lookup name valuation)
```

`Map.lookup` vraća `Maybe Int`: `Just value` ako je promenljiva pronađena i `Nothing` ako nije. Funkcija `fromMaybe` u drugom slučaju izaziva grešku, jer se term ne može izračunati bez vrednosti potrebne promenljive.

Za funkcijski term:

```haskell
evaluateTerm (Function symbol args) structure valuation =
    fromMaybe
        (error "Function not in structure")
        (Map.lookup symbol (functions structure)) $ argsList
  where
    argsList = map (\term -> evaluateTerm term structure valuation) args
```

Izraz `argsList` predstavlja listu **već izračunatih vrednosti** svih argumenata. Pronađena funkcija iz strukture se zatim primenjuje na tu listu. I konstante se interpretiraju na isti način, samo sa praznom listom argumenata.

### b) Interpretacija formula

Funkcija `evaluate` vraća istinitosnu vrednost formule. U slučaju atoma najpre izračunava termove, a zatim primenjuje relaciju iz strukture:

```haskell
evaluate (Atom symbol args) structure valuation =
    fromMaybe
        (error "Relation not in structure")
        (Map.lookup symbol (relations structure)) $ argsList
  where
    argsList = map (\term -> evaluateTerm term structure valuation) args
```

Za logičke konstante i veznike evaluaciju vršimo analogno iskaznoj logici.

Najvažnija razlika u odnosu na iskaznu logiku jeste interpretacija **kvantifikatora**. Formula `∀x F` je tačna ako je `F` tačna za **svaki** element domena, a `∃x F` ako postoji **bar jedan** element domena za koji je `F` tačna.

```haskell
evaluate (Forall var f) structure valuation =
    all (\value -> evaluate f structure (Map.insert var value valuation))
        (Set.toList (domain structure))

evaluate (Exists var f) structure valuation =
    any (\value -> evaluate f structure (Map.insert var value valuation))
        (Set.toList (domain structure))
```

Funkcija `Set.toList` izdvaja sve elemente domena. Za svaki element ponovo računamo istinitosnu vrednost tela formule, ali uz valuaciju u kojoj je kvantifikovana promenljiva dobila tu vrednost. `Map.insert` pritom privremeno zamenjuje eventualnu raniju vrednost iste promenljive, što odgovara vezivanju promenljive kvantifikatorom.

Na primer, u strukturi sa domenom `{0,1,2,3}` i sabiranjem po modulu 4, formula

```text
Ex. (~=(x, 0) & =(+(x, x), 0))
```

predstavlja tvrđenje `∃x (x ≠ 0 ∧ x + x = 0)`. Ona je tačna, jer možemo uzeti `x = 2`: broj `2` nije nula, a `2 + 2 ≡ 0 (mod 4)`.

Pošto se kvantifikatori proveravaju obilaskom svih elemenata, ovaj pristup radi za **konačne domene**. Za beskonačne domene bila bi potrebna drugačija tehnika rezonovanja.

## Zadatak 5 – Promenljive u termovima i formulama

### a) Promenljive u termu

Funkcija `termVariables` vraća skup imena svih promenljivih koje se pojavljuju u termu:

```haskell
termVariables :: Term -> Set String
termVariables (Variable name) = Set.singleton name
termVariables (Function _ args) =
    Set.unions (map termVariables args)
```

Promenljiva doprinosi jednočlanim skupom. Za složeni term nalazimo promenljive u svim argumentima i formiramo njihovu uniju. Korišćenjem tipa `Set` automatski uklanjamo ponavljanja.

Na primer, za `f(x, g(y, x))` rezultat je skup `{x, y}`.

### b) Sve i slobodne promenljive

Funkcija `allVariables` prolazi kroz celu formulu i prikuplja imena promenljivih, **uključujući** promenljive navedene uz kvantifikatore:

```haskell
allVariables (Atom _ args) = Set.unions (map termVariables args)
allVariables (Forall var f) = Set.insert var (allVariables f)
allVariables (Exists var f) = Set.insert var (allVariables f)
```

Za logičke veznike kombinuju se skupovi promenljivih njihovih podformula; konstante nemaju promenljivih.

Funkcija `freeVariables` radi slično, ali **uklanja** promenljive koje su vezane odgovarajućim kvantifikatorom:

```haskell
freeVariables (Forall var f) = Set.delete var (freeVariables f)
freeVariables (Exists var f) = Set.delete var (freeVariables f)
```

Na primer, za formulu `∀x (P(x, y) ∧ ∃z Q(z, x))` dobijamo:

- `allVariables`: `{x, y, z}`;
- `freeVariables`: `{y}`.

Promenljiva `x` vezana je spoljašnjim univerzalnim kvantifikatorom, a `z` unutrašnjim egzistencijalnim. Promenljiva `y` nije vezana nijednim kvantifikatorom.

### c) Provera prisustva promenljive

Za term proveru možemo neposredno svesti na pripadnost prethodno izračunatom skupu:

```haskell
containsTermVariable (Variable name) variable = name == variable
containsTermVariable term variable =
    Set.member variable (termVariables term)
```

Za formule poslednji argument funkcije `containsVariable` određuje da li nas interesuju **sva** ili samo **slobodna** pojavljivanja promenljive:

```haskell
containsVariable f variable allowBounded
    | allowBounded = Set.member variable (allVariables f)
    | otherwise = Set.member variable (freeVariables f)
```

Dakle, poziv `containsVariable f "x" True` ispituje da li se `x` bilo gde pojavljuje, dok `containsVariable f "x" False` ispituje da li postoji slobodno pojavljivanje `x`.

## Zadatak 6 – Supstitucija

Supstitucija promenljive `x` termom `t` znači da **slobodna pojavljivanja** promenljive `x` u formuli menjamo termom `t`. Posebno moramo voditi računa da se slobodne promenljive unutar `t` ne vežu slučajno za kvantifikatore polazne formule.

Na primer, ako u `∀y P(x, y)` neposredno zamenimo `x` termom `f(y)`, dobili bismo `∀y P(f(y), y)`. To nije ispravna supstitucija, jer bi kvantifikator `∀y` sada vezao i promenljivu `y` unutar ubačenog terma. Pre zamene zato preimenujemo vezanu promenljivu:

```text
∀y P(x, y)
    → ∀u1 P(x, u1)
    → ∀u1 P(f(y), u1)
```

Ovakvo preimenovanje vezane promenljive naziva se **alfa-preimenovanje**.

### a) Generisanje sveže promenljive

Funkcija `freshVariable` bira prvo ime oblika `u1`, `u2`, ... koje nije već upotrebljeno ni u formuli ni u termu:

```haskell
freshVariable :: Formula -> Term -> String
freshVariable formula term =
    head [candidate | num <- [1..]
         , let candidate = "u" ++ show num
         , Set.notMember candidate usedVariables]
  where
    usedVariables = Set.union (allVariables formula) (termVariables term)
```

Najpre pravimo skup svih iskorišćenih imena, a zatim pretražujemo beskonačan niz kandidata. Pošto u konačnoj formuli i termu postoji samo konačno mnogo imena, pronaći ćemo slobodno ime kad tad.

### b) Supstitucija u termovima

U termu ne postoje kvantifikatori, pa supstituciju sprovodimo jednostavnom rekurzijom:

```haskell
substituteTerm :: Term -> String -> Term -> Term
substituteTerm var@(Variable name) variable replacement
    | name == variable = replacement
    | otherwise = var
substituteTerm (Function symbol args) variable replacement =
    Function symbol (map (\term -> substituteTerm term variable replacement) args)
```

Kada naiđemo na traženu promenljivu, vraćamo term zamene. Sve ostale promenljive ostaju nepromenjene, dok se kod funkcijskih termova supstitucija rekurzivno obavlja u svim argumentima.

### c) Supstitucija ispod kvantifikatora

Najvažniji deo implementacije nalazi se u pomoćnoj funkciji `substituteQuantifier`. Ona je zajednička za univerzalni i egzistencijalni kvantifikator.

```haskell
substituteQuantifier
    :: (String -> Formula -> Formula)
    -> Formula
    -> String
    -> Formula
    -> String
    -> Term
    -> Formula
```

Argumenti su redom: konstruktor kvantifikatora (`Forall` ili `Exists`), originalna kvantifikovana formula, ime njene vezane promenljive, telo kvantifikatora, ime promenljive koju menjamo i zamenski term.

```haskell
substituteQuantifier constructor quantified bound formula variable replacement
    | bound == variable = quantified
    | not (containsVariable formula variable False) = quantified
    | containsTermVariable replacement bound =
        constructor fresh (substituteFormula renamed variable replacement)
    | otherwise = constructor bound (substituteFormula formula variable replacement)
  where
    fresh = freshVariable quantified replacement
    renamed = substituteFormula formula bound (Variable fresh)
```

Razmatramo četiri slučaja:

1. **Kvantifikator već vezuje promenljivu koju menjamo.** Ako je `bound == variable`, sva pojavljivanja te promenljive pod ovim kvantifikatorom su vezana njime (ili nekim unutrašnjim kvantifikatorom), pa supstituciju ne sprovodimo.
2. **U telu nema slobodnih pojavljivanja tražene promenljive.** Nema ničega što treba menjati, pa vraćamo originalnu formulu.
3. **Zamenski term sadrži promenljivu koju vezuje kvantifikator.** Postoji opasnost od neželjenog vezivanja. Zato biramo sveže ime, preimenujemo odgovarajuća vezana pojavljivanja i tek onda sprovodimo supstituciju.
4. **Nema opasnosti od vezivanja.** Supstituciju sprovodimo direktno unutar tela i ponovo konstruišemo isti kvantifikator.

U trećem slučaju izraz:

```haskell
renamed = substituteFormula formula bound (Variable fresh)
```

menja slobodna pojavljivanja `bound` u **telu** kvantifikatora. U odnosu na posmatrani spoljašnji kvantifikator, upravo su to pojavljivanja koja on vezuje. Ako u telu postoji unutrašnji kvantifikator koji vezuje isto ime, ta pojavljivanja se ne menjaju.

### d) Supstitucija u formulama

Funkcija `substituteFormula` koristi rekurziju po strukturi formule:

- logičke konstante ostaju nepromenjene;
- u atomu supstituišemo promenljivu u svakom argumentu pozivom `substituteTerm`;
- kod negacije i binarnih veznika rekurzivno obrađujemo podformule;
- kod kvantifikatora pozivamo `substituteQuantifier`.

Na primer, deo implementacije izgleda ovako:

```haskell
substituteFormula (Atom symbol args) variable replacement =
    Atom symbol (map (\term -> substituteTerm term variable replacement) args)
substituteFormula (And f g) variable replacement =
    And (substituteFormula f variable replacement)
        (substituteFormula g variable replacement)
substituteFormula formula@(Forall var f) variable replacement =
    substituteQuantifier Forall formula var f variable replacement
substituteFormula formula@(Exists var f) variable replacement =
    substituteQuantifier Exists formula var f variable replacement
```

Posmatrajmo primer zamene `x` termom `y + 1` u formuli `∃y (even(x) ∨ ¬even(x))`. Pošto se `y` pojavljuje u zamenskom termu, unutrašnji kvantifikator se prvo preimenuje, pa rezultat ima oblik:

```text
Eu1. (even(+(y, 1)) | ~even(+(y, 1)))
```

Slobodna promenljiva u rezultatu je sada `y`, pošto ona potiče iz ubačenog terma i ne sme postati vezana kvantifikatorom.

## Zadatak 7 – Primeri konačnih struktura

U završnom zadatku definišemo signaturu i dve strukture koje imaju **iste simbole**, ali različite domene i značenja aritmetičkih operacija.

Signatura sadrži konstante `0` i `1`, binarne funkcijske simbole `+` i `*`, unarnu relaciju `even` i binarnu relaciju `=`:

```haskell
moduloFourSignature = Signature
    { functionArities = Map.fromList
        [("0", 0), ("1", 0), ("+", 2), ("*", 2)]
    , relationArities = Map.fromList
        [("even", 1), ("=", 2)]
    }
```

U prvoj strukturi domen je `{0,1,2,3}`; sabiranje i množenje računaju se po modulu 4:

```haskell
plusModuloFour [left, right] = (left + right) `mod` 4
timesModuloFour [left, right] = (left * right) `mod` 4
```

U drugoj strukturi domen je `{0,1,2}`; operacije se računaju po modulu 3:

```haskell
plusModuloThree [left, right] = (left + right) `mod` 3
timesModuloThree [left, right] = (left * right) `mod` 3
```

Obe strukture koriste iste definicije relacija:

```haskell
isEven [value] = even value
equals [left, right] = left == right
```

Konstante su predstavljene funkcijama koje ne primaju nijedan argument, na primer `constant 0 [] = 0`.

Treba ispitati formulu:

```text
∃x (x ≠ 0 ∧ x + x = 0)
```

U Haskell-u je konstruišemo preko odgovarajućih termova i atoma:

```haskell
formula = Exists "x" (And isNonzero hasOrderTwo)
  where
    x = Variable "x"
    zero = Function "0" []
    xPlusX = Function "+" [x, x]
    isNonzero = Not (Atom "=" [x, zero])
    hasOrderTwo = Atom "=" [xPlusX, zero]
```

**U strukturi po modulu 4 formula je tačna.** Za `x = 2` važi `2 ≠ 0` i `2 + 2 ≡ 0 (mod 4)`. Zato:

```haskell
evaluate formula moduloFourStructure Map.empty
-- True
```

**U strukturi po modulu 3 formula je netačna.** Proverimo nenulte elemente domena: za `x = 1` važi `1 + 1 ≡ 2 (mod 3)`, a za `x = 2` važi `2 + 2 ≡ 1 (mod 3)`. Nijedan ne daje nulu, pa:

```haskell
evaluate formula moduloThreeStructure Map.empty
-- False
```

Za zatvorenu formulu (formulu u kojoj su sve promenljive vezane) nije potrebno unapred zadati vrednost promenljive `x`, pa je početna valuacija `Map.empty`. Kada se obradi kvantifikator `Exists "x"`, funkcija `evaluate` sama redom dodeljuje `x` vrednosti iz domena.

Na ovom primeru vidimo ključnu razliku između **formule** i **strukture**: sintaksno ista formula može biti tačna u jednoj strukturi, a netačna u drugoj. Njena istinitosna vrednost zavisi od interpretacije funkcijskih i relacijskih simbola i od izabranog domena.
