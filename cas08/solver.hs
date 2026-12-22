import qualified Data.Map as Map
import qualified Data.Set as Set
import Data.List (sortOn, find)
import System.Environment (getArgs)

type Atom = Int
type Literal = Int
type Clause = [Literal]
type CNF = [Clause]
type Valuation = Map.Map Atom Bool

literalValue :: Valuation -> Literal -> Maybe Bool
literalValue v l = case (Map.lookup (abs l) v) of
    Nothing -> Nothing
    Just val -> if l > 0 then (Just val) else (Just (not val)) 

clauseSatisfied :: Valuation -> Clause -> Bool
clauseSatisfied v c = any (== Just True) litValues
    where
        litValues = map (literalValue v) c

clauseConflict :: Valuation -> Clause -> Bool
clauseConflict v c = all (== Just False) litValues
    where
        litValues = map (literalValue v) c
 
hasConflict :: Valuation -> CNF -> Bool
hasConflict v cnf = any (== True) clauses 
    where
        clauses = map (clauseConflict v) cnf

unitLiteral :: Valuation -> Clause -> Maybe Literal
unitLiteral v c 
    | clauseSatisfied v c = Nothing
    | otherwise = case unassignedLiterals of
        [literal] -> Just literal
        _ -> Nothing

    where
        unassignedLiterals = [l | l <- c, (literalValue v l) == Nothing]

findUnitLiteral :: Valuation -> CNF -> Maybe Literal
findUnitLiteral v [] = Nothing
findUnitLiteral v (c : cs) = case (unitLiteral v c) of
    Just literal -> Just literal
    Nothing -> findUnitLiteral v cs

assignLiteral :: Literal -> Valuation -> Valuation
assignLiteral l v = Map.insert (abs l) (l > 0) v 

pureLiterals :: CNF -> [Literal]
pureLiterals cnf = sortOn (abs) $ Set.toList pureTrueLiterals ++ map negate (Set.toList pureFalseLiterals)
    where 
        trueLiterals = Set.fromList [l | c <- cnf, l <- c, l > 0]
        falseLiterals = Set.fromList [abs l | c <- cnf, l <- c, l < 0]

        pureTrueLiterals = Set.difference trueLiterals falseLiterals
        pureFalseLiterals = Set.difference falseLiterals trueLiterals

nextAtom :: Int -> Valuation -> Maybe Atom
nextAtom n v = find (\atom -> Map.lookup atom v == Nothing) [1..n]

solve :: CNF -> Int -> Maybe Valuation
solve cnf atomCount = dpll initValuation
    where
        initValuation = foldr assignLiteral Map.empty (pureLiterals cnf)

        dpll valuation 
            | hasConflict valuation cnf = Nothing
            | Just literal <- findUnitLiteral valuation cnf = dpll (assignLiteral literal valuation)
            | Just atom <- nextAtom atomCount valuation = case dpll (Map.insert atom True valuation) of 
                Just solution -> Just solution
                Nothing -> dpll (Map.insert atom False valuation)
            |  otherwise = Just valuation

splitClauses :: [Literal] -> CNF
splitClauses [] = []
splitClauses literals = clause : splitClauses afterClause 
    where
        clause = takeWhile (/= 0) literals
        afterClause = drop 1 $ dropWhile (/= 0) literals

parseDimacs :: String -> (Int, CNF)
parseDimacs input = (atomCount, splitClauses (map read literals))
    where
        relevantLines = [words line | line <- lines input
                                    , not (null (words line))
                                    , head (words line) /= "c"
                                    )]

        header = head [tokens | tokens <- relevantLines, head tokens == "p"]
        atomCount = read (header !! 2)

        literals = concat [tokens | tokens <- relevantLines, head tokens /= "p"]

formatSolution :: Maybe Valuation -> String
formatSolution Nothing = "UNSAT\n"
formatSolution (Just solution) = "SAT\n" ++ unwords (map show literals) ++ " 0\n"
    where   
        literals = [if val then atom else (negate atom) | (atom, val) <- Map.toList solution]

writeSolution :: FilePath -> Maybe Valuation -> IO ()
writeSolution path solution = writeFile path (formatSolution solution)

main = do
    arguments <- getArgs
    case arguments of
        [filePath] -> do
            input <- readFile filePath
            let (atomCount, cnf) = parseDimacs input
            writeSolution "model.out" (solve cnf atomCount)
        _ -> putStrLn "Usage: ./solver filePath"
