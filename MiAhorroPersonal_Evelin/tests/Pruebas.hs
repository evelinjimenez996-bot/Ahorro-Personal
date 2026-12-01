{-# LANGUAGE OverloadedStrings #-}
module Main where
import Ahorro
import Data.Time (fromGregorian)
import Control.Monad (unless)

comprobar :: String -> Bool -> IO ()
comprobar nombre bien = unless bien (fail nombre)

main :: IO ()
main = do
    let hoy = fromGregorian 2026 12 1
        Right d1 = establecerMeta 1000000 vacio
        Right d2 = registrar hoy (NuevoAhorro 20000 hoy "Primero") d1
        Right d3 = registrar hoy (NuevoAhorro 10000 hoy "Segundo") d2
        Right d4 = registrar hoy (NuevoAhorro 5000 hoy "Tercero") d3
        Right d5 = eliminar 2 d4
    comprobar "Total de 350 pesos" (total d4 == 35000)
    comprobar "Restan 9650 pesos" (restante d4 == 965000)
    comprobar "Progreso 3.5%" (abs (porcentaje d4 - 3.5) < 0.00001)
    comprobar "Estimacion 28 semanas" (semanasRestantes hoy d4 == 28)
    comprobar "Eliminar segunda aportacion" (total d5 == 25000)
    comprobar "Rechazar meta invalida" (case establecerMeta 0 vacio of Left _ -> True; _ -> False)
    comprobar "Rechazar ahorro sin meta" (case registrar hoy (NuevoAhorro 100 hoy "Prueba") vacio of Left _ -> True; _ -> False)
    comprobar "Rechazar fecha futura" (case registrar hoy (NuevoAhorro 100 (fromGregorian 2026 12 2) "Prueba") d1 of Left _ -> True; _ -> False)
    putStrLn "Todas las pruebas de calculo pasaron."
