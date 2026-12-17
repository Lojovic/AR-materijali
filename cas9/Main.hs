import qualified Data.Map as Map
import Data.Map (Map)
import qualified Data.Set as Set
import Data.Set (Set)
import Data.Maybe (fromMaybe)


data Term = 
      Variable String
    | Function String [Term]
    deriving (Eq)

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

commaSeparated :: [String] -> String
commaSeparated [] = ""
commaSeparated [value] = value
commaSeparated (val : vals) = val ++ ", " ++ (commaSeparated vals)

instance Show Term where
    show (Variable name) = name
    show (Function symbol []) = symbol
    show (Function symbol args) = symbol ++ "(" ++ commaSeparated (map show args) ++ ")"

instance Show Formula where
    show TRUE = "T"
    show FALSE = "F"
    show (Atom symbol []) = symbol
    show (Atom symbol args) = symbol ++ "(" ++ commaSeparated (map show args) ++ ")"
    show (Not f) = "~" ++ show f
    show (And f g) = "(" ++ show f ++ " & " ++ show g ++ ")"
    show (Or f g) = "(" ++ show f ++ " | " ++ show g ++ ")"
    show (Imp f g) = "(" ++ show f ++ " -> " ++ show g ++ ")"
    show (Iff f g) = "(" ++ show f ++ " <-> " ++ show g ++ ")"
    show (Forall var f) = "A" ++ var ++ ". " ++ show f 
    show (Exists var f) = "E" ++ var ++ ". " ++ show f 

data Signature = Signature {
      functionArities :: Map String Int
    , relationArities :: Map String Int
}

type Domain = Set Int
type DomainFunction = [Int] -> Int
type DomainRelation = [Int] -> Bool 

data LStructure = LStructure {
      signature :: Signature
    , domain :: Domain
    , functions :: Map String DomainFunction
    , relations :: Map String DomainRelation
}

type Valuation = Map String Int

checkTermSignature :: Term -> Signature -> Bool
checkTermSignature (Variable _) _ = True 
checkTermSignature (Function symbol args) signature =
    Map.lookup symbol (functionArities signature) == Just (length args)
    && all (\term -> checkTermSignature term signature) args  

checkSignature :: Formula -> Signature -> Bool
checkSignature TRUE _ = True
checkSignature FALSE _ = True
checkSignature (Atom symbol args) signature = 
    Map.lookup symbol (relationArities signature) == Just (length args)
    && all (\term -> checkTermSignature term signature) args  
checkSignature (Not f) signature = checkSignature f signature
checkSignature (And f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Or f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Imp f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Iff f g) signature =
    checkSignature f signature && checkSignature g signature
checkSignature (Forall var f) signature = checkSignature f signature
checkSignature (Exists var f) signature = checkSignature f signature

evaluateTerm :: Term -> LStructure -> Valuation -> Int
evaluateTerm (Variable name) structure valuation =
    fromMaybe
    (error "Variable not in valuation")
    (Map.lookup name valuation)
evaluateTerm (Function symbol args) structure valuation =
    fromMaybe
    (error "Function not in structure")
    (Map.lookup symbol (functions structure)) $ argsList
    where
        argsList = map (\term -> evaluateTerm term structure valuation) args

evaluate :: Formula -> LStructure -> Valuation -> Bool
evaluate TRUE _ _ = True
evaluate FALSE _ _ = False
evaluate (Atom symbol args) structure valuation =
    fromMaybe
    (error "Relation not in structure")
    (Map.lookup symbol (relations structure)) $ argsList
    where
        argsList = map (\term -> evaluateTerm term structure valuation) args
evaluate (Not f) structure valuation = not $ evaluate f structure valuation
evaluate (And f g) structure valuation =
    evaluate f structure valuation && evaluate g structure valuation
evaluate (Or f g) structure valuation =
    evaluate f structure valuation || evaluate g structure valuation
evaluate (Imp f g) structure valuation =
    (not $ evaluate f structure valuation) || evaluate g structure valuation
evaluate (Iff f g) structure valuation =
    evaluate f structure valuation == evaluate g structure valuation
evaluate (Forall var f) structure valuation =
    all (\value -> evaluate f structure (Map.insert var value valuation))
        (Set.toList (domain structure))
evaluate (Exists var f) structure valuation =
    any (\value -> evaluate f structure (Map.insert var value valuation))
        (Set.toList (domain structure))

termVariables :: Term -> Set String
termVariables (Variable name) = Set.singleton name
termVariables (Function _ args) =
    Set.unions (map termVariables args)

allVariables :: Formula -> Set String
allVariables TRUE = Set.empty
allVariables FALSE = Set.empty
allVariables (Atom _ args) =
    Set.unions (map termVariables args)
allVariables (Not f) = allVariables f
allVariables (And f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Or f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Imp f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Iff f g) = 
    Set.union (allVariables f) (allVariables g)
allVariables (Forall var f) = 
    Set.insert var (allVariables f)
allVariables (Exists var f) = 
    Set.insert var (allVariables f)

freeVariables :: Formula -> Set String
freeVariables TRUE = Set.empty
freeVariables FALSE = Set.empty
freeVariables (Atom _ args) =
    Set.unions (map termVariables args)
freeVariables (Not f) = freeVariables f
freeVariables (And f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Or f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Imp f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Iff f g) = 
    Set.union (freeVariables f) (freeVariables g)
freeVariables (Forall var f) = 
    Set.delete var (freeVariables f)
freeVariables (Exists var f) = 
    Set.delete var (freeVariables f)

containsTermVariable :: Term -> String -> Bool
containsTermVariable (Variable name) variable = name == variable
containsTermVariable term variable =
    Set.member variable (termVariables term)

containsVariable :: Formula -> String -> Bool -> Bool
containsVariable f variable allowBounded
    | allowBounded = Set.member variable (allVariables f)
    | otherwise = Set.member variable (freeVariables f)

freshVariable :: Formula -> Term -> String
freshVariable formula term =
    head [candidate |  num <- [1..]
                , let candidate = "u" ++ show num
                , Set.notMember candidate usedVariables]
    where
        usedVariables = Set.union (allVariables formula) (termVariables term)

substituteTerm :: Term -> String -> Term -> Term
substituteTerm var@(Variable name) variable replacement
    | name == variable = replacement
    | otherwise = var 
substituteTerm (Function symbol args) variable replacement =
    Function symbol (map (\term -> substituteTerm term variable replacement) args)

substituteQuantifier
    :: (String -> Formula -> Formula)
    -> Formula
    -> String
    -> Formula
    -> String
    -> Term
    -> Formula

substituteQuantifier constructor quantified bound formula variable replacement 
    | bound == variable = quantified
    | not (containsVariable formula variable False) = quantified
    | containsTermVariable replacement bound =
        constructor fresh (substituteFormula renamed variable replacement)
    | otherwise = constructor bound (substituteFormula formula variable replacement)
    where
        fresh = freshVariable quantified replacement
        renamed = substituteFormula formula bound (Variable fresh)

substituteFormula :: Formula -> String -> Term -> Formula
substituteFormula TRUE _ _ = TRUE
substituteFormula FALSE _ _ = FALSE
substituteFormula (Atom symbol args) variable replacement =
    Atom symbol (map (\term -> substituteTerm term variable replacement) args)
substituteFormula (Not f) variable replacement = Not (substituteFormula f variable replacement)
substituteFormula (And f g) variable replacement =
    And (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula (Or f g) variable replacement =
    Or (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula (Imp f g) variable replacement =
    Imp (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula (Iff f g) variable replacement =
    Iff (substituteFormula f variable replacement) (substituteFormula g variable replacement)
substituteFormula formula@(Forall var f) variable replacement =
    substituteQuantifier Forall formula var f variable replacement 
substituteFormula formula@(Exists var f) variable replacement =
    substituteQuantifier Exists formula var f variable replacement

moduloFourSignature :: Signature
moduloFourSignature =
    Signature
        { functionArities = Map.fromList
            [("0", 0), ("1", 0), ("+", 2), ("*", 2)]
        , relationArities = Map.fromList
            [("even", 1), ("=", 2)]
        }

moduloFourStructure :: LStructure
moduloFourStructure =
    LStructure
        { signature = moduloFourSignature
        , domain = Set.fromList [0, 1, 2, 3]
        , functions = Map.fromList
            [ ("0", constant 0)
            , ("1", constant 1)
            , ("+", plusModuloFour)
            , ("*", timesModuloFour)
            ]
        , relations = Map.fromList
            [ ("even", isEven)
            , ("=", equals)
            ]
        }


moduloThreeStructure :: LStructure
moduloThreeStructure =
    LStructure
        { signature = moduloFourSignature
        , domain = Set.fromList [0, 1, 2]
        , functions = Map.fromList
            [ ("0", constant 0)
            , ("1", constant 1)
            , ("+", plusModuloThree)
            , ("*", timesModuloThree)
            ]
        , relations = Map.fromList
            [ ("even", isEven)
            , ("=", equals)
            ]
        }

constant :: Int -> DomainFunction
constant value [] = value
constant _ _ = error "A constant expects no arguments"


plusModuloFour :: DomainFunction
plusModuloFour [left, right] = (left + right) `mod` 4
plusModuloFour _ = error "+ expects two arguments"


timesModuloFour :: DomainFunction
timesModuloFour [left, right] = (left * right) `mod` 4
timesModuloFour _ = error "* expects two arguments"


plusModuloThree :: DomainFunction
plusModuloThree [left, right] = (left + right) `mod` 3
plusModuloThree _ = error "+ expects two arguments"


timesModuloThree :: DomainFunction
timesModuloThree [left, right] = (left * right) `mod` 3
timesModuloThree _ = error "* expects two arguments"


isEven :: DomainRelation
isEven [value] = even value
isEven _ = error "even expects one argument"


equals :: DomainRelation
equals [left, right] = left == right
equals _ = error "= expects two arguments"


formula :: Formula
formula =
    Exists "x" (And isNonzero hasOrderTwo)
  where
    x = Variable "x"
    zero = Function "0" []
    xPlusX = Function "+" [x, x]
    isNonzero = Not (Atom "=" [x, zero])
    hasOrderTwo = Atom "=" [xPlusX, zero]


substitution :: Formula
substitution =
    substituteFormula existsY "x" yPlusOne
  where
    x = Variable "x"
    y = Variable "y"
    one = Function "1" []
    yPlusOne = Function "+" [y, one]
    evenX = Atom "even" [x]
    existsY = Exists "y" (Or evenX (Not evenX))


main = do 
    let f = (Function "f" 
            [(Variable "x"), 
                (Function "g" [(Function "a" [])])
            ])
    print f

    let g = Forall "x" (Imp 
                        (Atom "P" [(Variable "x")]) 
                        (Atom "Q" [Function "f" [Variable "x"]]))
    print g

    print formula
    print (checkSignature formula moduloFourSignature)
    print (evaluate formula moduloFourStructure Map.empty)
    print (evaluate formula moduloThreeStructure Map.empty)
    print substitution
    print (evaluate substitution moduloFourStructure (Map.fromList [("y", 1)]))
    print (freeVariables substitution)

