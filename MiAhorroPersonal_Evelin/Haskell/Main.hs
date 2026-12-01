{-# LANGUAGE OverloadedStrings #-}
module Main where

import Ahorro
import Control.Concurrent.MVar (MVar, newMVar, readMVar, modifyMVar)
import Control.Exception (IOException, try)
import Control.Monad.IO.Class (liftIO)
import Data.Aeson (eitherDecodeStrict', encode, object, (.=))
import qualified Data.ByteString as BS
import qualified Data.ByteString.Lazy as BL
import Data.Text (Text)
import Data.Time (Day, getZonedTime, zonedTimeToLocalTime, localDay)
import Network.HTTP.Types.Status (status400, status403, status500)
import qualified Network.Wai.Handler.Warp as Warp
import System.Directory (doesFileExist, renameFile)
import System.IO (hSetEncoding, stdout, stderr, utf8)
import Web.Scotty

archivo :: FilePath
archivo = "datos.json"

hoyLocal :: IO Day
hoyLocal = localDay . zonedTimeToLocalTime <$> getZonedTime

cargar :: IO Datos
cargar = do
    existe <- doesFileExist archivo
    if not existe then pure vacio else do
        contenido <- BS.readFile archivo
        case eitherDecodeStrict' contenido of
            Left e -> ioError (userError ("datos.json no es valido. No se modifico el archivo: " ++ e))
            Right d -> pure d

guardar :: Datos -> IO ()
guardar d = do
    BL.writeFile (archivo ++ ".tmp") (encode d)
    renameFile (archivo ++ ".tmp") archivo

-- La MVar serializa las escrituras y evita perder aportaciones simultaneas.
modificar :: MVar Datos -> Day -> (Datos -> Either Text Datos) -> ActionM ()
modificar estado hoy operacion = do
    resultado <- liftIO $ try $ modifyMVar estado $ \anterior ->
        case operacion anterior of
            Left errorTexto -> pure (anterior, Left errorTexto)
            Right nuevo -> do
                guardar nuevo
                pure (nuevo, Right nuevo)
    case (resultado :: Either IOException (Either Text Datos)) of
        Left e -> do
            liftIO (print e)
            status status500
            json (object ["error" .= ("No se pudo guardar datos.json. Revisa los permisos de la carpeta." :: Text)])
        Right (Left e) -> do
            status status400
            json (object ["error" .= e])
        Right (Right d) -> json (resumen hoy d)

-- Solo se aceptan cambios desde la interfaz local (o clientes sin Origin).
verificarOrigen :: ActionM ()
verificarOrigen = do
    origen <- header "Origin"
    case origen of
        Nothing -> pure ()
        Just "http://localhost:3000" -> pure ()
        Just "http://127.0.0.1:3000" -> pure ()
        _ -> do
            status status403
            json (object ["error" .= ("Origen no permitido." :: Text)])
            finish

main :: IO ()
main = do
    hSetEncoding stdout utf8
    hSetEncoding stderr utf8
    existe <- doesFileExist "web/index.html"
    if not existe then ioError (userError "Ejecuta el proyecto desde la carpeta MiAhorroPersonal.") else pure ()
    inicial <- cargar
    estado <- newMVar inicial
    app <- scottyApp $ do
        get "/" $ do
            setHeader "Content-Type" "text/html; charset=utf-8"
            file "web/index.html"
        get "/estilos.css" $ do
            setHeader "Content-Type" "text/css; charset=utf-8"
            file "web/estilos.css"
        get "/app.js" $ do
            setHeader "Content-Type" "application/javascript; charset=utf-8"
            file "web/app.js"
        get "/api/datos" $ do
            setHeader "Cache-Control" "no-store"
            hoy <- liftIO hoyLocal
            d <- liftIO (readMVar estado)
            json (resumen hoy d)
        post "/api/meta" $ do
            verificarOrigen
            solicitud <- jsonData
            hoy <- liftIO hoyLocal
            modificar estado hoy (establecerMeta (nuevaMeta solicitud))
        post "/api/ahorros" $ do
            verificarOrigen
            solicitud <- jsonData
            hoy <- liftIO hoyLocal
            modificar estado hoy (registrar hoy solicitud)
        delete "/api/ahorros/:id" $ do
            verificarOrigen
            identificador <- pathParam "id"
            hoy <- liftIO hoyLocal
            modificar estado hoy (eliminar identificador)
    let ajustes = Warp.setHost "127.0.0.1" $ Warp.setPort 3000 $
                  Warp.setBeforeMainLoop (putStrLn "Mi Ahorro Personal listo: http://localhost:3000") Warp.defaultSettings
    Warp.runSettings ajustes app
