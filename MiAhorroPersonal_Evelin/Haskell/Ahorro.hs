{-# LANGUAGE DeriveGeneric #-}
{-# LANGUAGE OverloadedStrings #-}
module Ahorro where
import Prelude hiding (id)

import Data.Aeson (FromJSON, ToJSON, Value, object, (.=))
import Data.List (sortOn)
import Data.Ord (Down(..))
import Data.Text (Text)
import qualified Data.Text as T
import Data.Time (Day, diffDays)
import GHC.Generics (Generic)

-- El dinero se guarda en centavos enteros para evitar errores de redondeo.
data Aportacion = Aportacion
    { id :: Integer
    , cantidad :: Integer
    , fecha :: Day
    , motivo :: Text
    } deriving (Show, Eq, Generic)
instance FromJSON Aportacion
instance ToJSON Aportacion

data Datos = Datos
    { meta :: Integer
    , ahorros :: [Aportacion]
    , siguienteId :: Integer
    } deriving (Show, Eq, Generic)
instance FromJSON Datos
instance ToJSON Datos

data NuevaMeta = NuevaMeta { nuevaMeta :: Integer } deriving (Generic)
instance FromJSON NuevaMeta

data NuevoAhorro = NuevoAhorro
    { monto :: Integer, dia :: Day, descripcion :: Text }
    deriving (Generic)
instance FromJSON NuevoAhorro

vacio :: Datos
vacio = Datos 0 [] 1

limite :: Integer
limite = 100000000000 -- 1,000,000,000 MXN

establecerMeta :: Integer -> Datos -> Either Text Datos
establecerMeta n d
    | n <= 0 || n > limite = Left "Ingresa una meta valida entre $0.01 y $1,000,000,000."
    | otherwise = Right d { meta = n }

registrar :: Day -> NuevoAhorro -> Datos -> Either Text Datos
registrar hoy solicitud d
    | meta d <= 0 = Left "Primero establece tu meta de ahorro."
    | monto solicitud <= 0 || monto solicitud > limite = Left "La cantidad no es valida."
    | total d + monto solicitud > limite = Left "Se alcanzo el limite de ahorro permitido."
    | dia solicitud > hoy = Left "No puedes registrar un ahorro con una fecha futura."
    | T.null limpio = Left "Escribe el motivo de tu ahorro."
    | T.length limpio > 500 = Left "El motivo no debe superar 500 caracteres."
    | otherwise = Right d { ahorros = nuevo : ahorros d, siguienteId = siguienteId d + 1 }
  where
    limpio = T.strip (descripcion solicitud)
    nuevo = Aportacion (siguienteId d) (monto solicitud) (dia solicitud) limpio

eliminar :: Integer -> Datos -> Either Text Datos
eliminar n d
    | length restantes == length (ahorros d) = Left "No se encontro el registro."
    | otherwise = Right d { ahorros = restantes }
  where restantes = filter (\a -> Ahorro.id a /= n) (ahorros d)

total :: Datos -> Integer
total = sum . map cantidad . ahorros

restante :: Datos -> Integer
restante d = max 0 (meta d - total d)

porcentaje :: Datos -> Double
porcentaje d
    | meta d <= 0 = 0
    | otherwise = min 100 (100 * fromIntegral (total d) / fromIntegral (meta d))

semanasTranscurridas :: Day -> Datos -> Integer
semanasTranscurridas hoy d = case map fecha (ahorros d) of
    [] -> 1
    fs -> max 1 ((max 0 (diffDays hoy (minimum fs)) + 7) `div` 7)

promedioSemanal :: Day -> Datos -> Double
promedioSemanal hoy d = fromIntegral (total d) / fromIntegral (semanasTranscurridas hoy d)

semanasRestantes :: Day -> Datos -> Integer
semanasRestantes hoy d
    | total d <= 0 || restante d == 0 = 0
    | otherwise = (restante d * semanasTranscurridas hoy d + total d - 1) `div` total d

mensaje :: Datos -> Text
mensaje d
    | meta d <= 0 = "Todo gran objetivo comienza con una pequeña decisión. ¡Empieza hoy!"
    | total d >= meta d = "¡Felicidades! Has alcanzado tu meta de ahorro. Tu esfuerzo ha dado resultados."
    | porcentaje d >= 75 = "¡Estás muy cerca! No te rindas, cada aportación te acerca a tu objetivo."
    | porcentaje d >= 40 = "Vas por muy buen camino. La constancia es más importante que la cantidad."
    | total d > 0 = "Cada peso cuenta. Sigue ahorrando a tu propio ritmo y confía en tu progreso."
    | otherwise = "El mejor momento para comenzar es hoy. ¡Tú puedes lograrlo!"

resumen :: Day -> Datos -> Value
resumen hoy d = object
    [ "meta" .= meta d
    , "total" .= total d
    , "restante" .= restante d
    , "porcentaje" .= porcentaje d
    , "aportaciones" .= length (ahorros d)
    , "promedioSemanal" .= promedioSemanal hoy d
    , "semanasRestantes" .= semanasRestantes hoy d
    , "mensaje" .= mensaje d
    , "ahorros" .= sortOn (\a -> (Down (fecha a), Down (Ahorro.id a))) (ahorros d)
    ]
