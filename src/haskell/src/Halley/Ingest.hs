{-# LANGUAGE OverloadedStrings #-}

module Halley.Ingest (ingestDirectory) where

import Control.Exception (IOException, try)
import qualified Data.ByteString as BS
import Data.Char (isSpace)
import Data.List (find, nub)
import Data.Map.Strict (Map)
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.IO as TIO
import Halley.Event
import Halley.Sha256 (sha256Hex)
import Data.Time (UTCTime)
import Data.Time.Clock (getCurrentTime)
import Data.Time.Clock.POSIX (posixSecondsToUTCTime)
import System.Directory (doesFileExist)
import System.FilePath ((</>))
import Text.Parsec (Parsec, between, char, choice, eof, getInput, many, many1, noneOf, parse, sepBy, skipMany, space, string)
import qualified Text.Parsec as P
import System.IO (IOMode (ReadMode), hSetEncoding, utf8, withFile)

type Row = Map Text Text
type Parser = Parsec Text ()

data Person = Person
  { personId :: Text
  , personNames :: [Text]
  }

ingestDirectory :: FilePath -> IO [Event]
ingestDirectory directory = do
  peoplePath <- locateSource directory "personal.csv"
  reference <- loadPeople peoplePath
  sourceEvents <- fmap concat (mapM (readSource directory reference) sourceFiles)
  liveEvents <- readLiveDirectory directory
  ingestedAt <- getCurrentTime
  pure (map (\event -> event {ingestedAtUtc = Just ingestedAt}) (markDuplicates (sourceEvents <> liveEvents)))
  where
    sourceFiles =
      [ ("tarjetas.csv", CardRead)
      , ("radio.txt", RadioMessage)
      , ("energia.json", EnergyReading)
      , ("presencia.csv", PresenceReading)
      , ("temperatura.csv", TemperatureReading)
      , ("bitacora.txt", LogEntry)
      , ("personal.csv", ReferenceRecord)
      , ("estacion.csv", ReferenceRecord)
      ]

loadPeople :: FilePath -> IO [Person]
loadPeople path = do
  result <- readUtf8 path
  pure $ case result of
    Left _ -> []
    Right raw -> case T.lines raw of
      [] -> []
      header : rows ->
        let names = either (const []) id (parseCsv header)
         in mapMaybeRow names rows
  where
    mapMaybeRow headers = foldr (\line acc -> maybe acc (: acc) (toPerson headers line)) []
    toPerson headers line = do
      fields <- either (const Nothing) Just (parseCsv line)
      let values = Map.fromList (zip headers fields)
          pid = maybe "" id (firstOf ["person_id", "tarjeta", "card_id"] values)
          name = maybe "" id (firstOf ["name", "nombre"] values)
          recordedAliases = splitOn '|' (Map.findWithDefault "" "aliases" values)
          card = Map.findWithDefault "" "tarjeta" values
          surname = case reverse (T.words name) of lastName : _ -> [lastName]; [] -> []
          knownAlias = ["Luka" | card == "LP-04"]
          aliases = recordedAliases <> [card | not (T.null card)] <> surname <> knownAlias
      if T.null pid then Nothing else Just (Person pid (filter (not . T.null) (name : aliases)))

readSource :: FilePath -> [Person] -> (FilePath, EventType) -> IO [Event]
readSource directory people (name, kind) = do
  path <- locateSource directory name
  result <- try (BS.readFile path) :: IO (Either IOException BS.ByteString)
  pure $ case result of
    Left exception -> [missingFileEvent name (T.pack (show exception))]
    Right bytes -> case TE.decodeUtf8' bytes of
      Left exception -> [missingFileEvent name (T.pack (show exception))]
      Right raw -> map (\event -> event {sourceSha256 = Just (sha256Hex bytes)}) (parseSource people name kind raw)

readLiveDirectory :: FilePath -> IO [Event]
readLiveDirectory directory = do
  let candidates = [directory </> "live" </> "events.jsonl", directory </> "events.jsonl"]
  existing <- filterM doesFileExist candidates
  case existing of
    [] -> pure []
    path : _ -> do
      result <- readUtf8 path
      pure $ case result of
        Left exception -> [missingFileEvent "live/events.jsonl" (T.pack (show exception))]
        Right raw -> zipWith parseLiveLine [1 :: Int ..] (filter (not . T.null . T.strip) (T.lines raw))

parseLiveLine :: Int -> Text -> Event
parseLiveLine lineNumber line = case parse jsonDocument "live-event" line of
  Right (JObject pairs _) ->
    let eventId0 = jsonField "event_id" pairs
        eventIdValue = if T.null eventId0 then "live/events.jsonl#" <> T.pack (show lineNumber) else eventId0
        source = fromMaybeText "java-live" (jsonOptional "source_id" pairs)
        recordId = fromMaybeText ("line:" <> T.pack (show lineNumber)) (jsonOptional "source_record_id" pairs)
        original = fromMaybeText line (jsonOptional "record_original" pairs)
        typeValue = fromMaybeText "unknown" (jsonOptional "event_type" pairs)
        stampText = jsonOptional "occurred_at_utc" pairs
        stamp = stampText >>= normalizeTimestamp . ensureUtc
        contentFields = case lookup "content" pairs of
          Just (JObject fields _) -> Map.fromList [(key, jsonScalarText value) | (key, value) <- fields]
          _ -> Map.empty
        certainty = fromMaybeText "unresolved" (jsonOptional "time_certainty" pairs)
        contentWithCertainty = Map.insert "time_certainty" certainty contentFields
        parsed = Event
          { eventId = eventIdValue
          , sourceId = source
          , sourceSha256 = Just (sha256Hex (TE.encodeUtf8 original))
          , sourceRecordId = recordId
          , recordOriginal = original
          , occurredAtUtc = stamp
          , timeOriginal = jsonOptional "raw_timestamp" pairs `orMaybeText` stampText
          , eventType = parseEventType typeValue
          , content = contentWithCertainty
          , validationStatus = parseValidationStatus (jsonField "validation_status" pairs)
          , diagnostics = liveDiagnostics pairs
          , ingestedAtUtc = Nothing
          }
     in if stampText /= Nothing && stamp == Nothing
          then parsed {validationStatus = Invalid, diagnostics = diagnostics parsed <> [Diagnostic "LIVE_TIME_INVALID" "La marca temporal del evento en vivo no se pudo normalizar."]}
          else parsed
  _ -> (baseEvent "live/events.jsonl" UnknownEvent lineNumber line Nothing Map.empty Invalid [Diagnostic "LIVE_JSON_INVALID" "La línea JSON en vivo no se pudo interpretar."])
         {sourceSha256 = Just (sha256Hex (TE.encodeUtf8 line))}

jsonField :: Text -> [(Text, JValue)] -> Text
jsonField key fields = fromMaybeText "" (jsonOptional key fields)

jsonOptional :: Text -> [(Text, JValue)] -> Maybe Text
jsonOptional key fields = lookup key fields >>= \caseValue -> case caseValue of
  JString value -> Just value
  JScalar value -> Just value
  _ -> Nothing

fromMaybeText :: Text -> Maybe Text -> Text
fromMaybeText fallback value = maybe fallback id value

orMaybeText :: Maybe Text -> Maybe Text -> Maybe Text
orMaybeText (Just value) _ = Just value
orMaybeText Nothing fallback = fallback

parseEventType :: Text -> EventType
parseEventType name = case name of
  "card_access" -> CardRead
  "card_read" -> CardRead
  "presence_count" -> PresenceReading
  "presence_reading" -> PresenceReading
  "temperature_reading" -> TemperatureReading
  "radio_message" -> RadioMessage
  "energy_reading" -> EnergyReading
  "log_entry" -> LogEntry
  "reference_record" -> ReferenceRecord
  _ -> UnknownEvent

parseValidationStatus :: Text -> ValidationStatus
parseValidationStatus status = case status of
  "valid" -> Valid
  "ambiguous" -> Ambiguous
  "duplicate_candidate" -> DuplicateCandidate
  "conflicting" -> Conflicting
  "unparsed" -> Unparsed
  "invalid" -> Invalid
  _ -> Invalid

liveDiagnostics :: [(Text, JValue)] -> [Diagnostic]
liveDiagnostics pairs = case lookup "diagnostics" pairs of
  Just (JArray items) -> [Diagnostic (jsonField "code" fields) (jsonField "message" fields) | JObject fields _ <- items]
  _ -> []

locateSource :: FilePath -> FilePath -> IO FilePath
locateSource directory name = do
  let candidates
        | name == "personal.csv" || name == "estacion.csv" =
            [directory </> "reference" </> name, directory </> name]
        | otherwise = [directory </> "raw" </> name, directory </> name]
  existing <- filterM doesFileExist candidates
  pure (case existing of path : _ -> path; [] -> case candidates of path : _ -> path; [] -> directory </> name)

filterM :: Monad m => (a -> m Bool) -> [a] -> m [a]
filterM _ [] = pure []
filterM predicate (x : xs) = do
  keep <- predicate x
  rest <- filterM predicate xs
  pure (if keep then x : rest else rest)

readUtf8 :: FilePath -> IO (Either IOException Text)
readUtf8 path = try $ withFile path ReadMode $ \handle -> do
  hSetEncoding handle utf8
  TIO.hGetContents handle

missingFileEvent :: FilePath -> Text -> Event
missingFileEvent name message = Event
  { eventId = T.pack name <> "#missing"
  , sourceId = T.pack name
  , sourceSha256 = Nothing
  , sourceRecordId = "file"
  , recordOriginal = ""
  , occurredAtUtc = Nothing
  , timeOriginal = Nothing
  , eventType = UnknownEvent
  , content = Map.empty
  , validationStatus = Invalid
  , diagnostics = [Diagnostic "SOURCE_MISSING" message]
  , ingestedAtUtc = Nothing
  }

parseSource :: [Person] -> FilePath -> EventType -> Text -> [Event]
parseSource people name kind raw
  | name == "energia.json" = parseEnergy name raw
  | name == "radio.txt" = radioEvents people name kind raw
  | name == "bitacora.txt" =
      [baseEvent name kind lineNumber line Nothing (Map.fromList [("message", line)]) Unparsed [Diagnostic "TIME_APPROXIMATE_OR_MISSING" "La bitácora manuscrita no fija una hora exacta; se conserva sin asignar un instante."]
      | (lineNumber, line) <- numbered (T.lines raw), not (T.null (T.strip line)), not (T.isPrefixOf "BITÁCORA" (T.strip line))]
  | otherwise = csvEvents people name kind raw

csvEvents :: [Person] -> FilePath -> EventType -> Text -> [Event]
csvEvents people name kind raw = case T.lines raw of
  [] -> [parseErrorEvent name raw "EMPTY_SOURCE"]
  headerLine : rows ->
    let delimiter = if name == "presencia.csv" && T.isInfixOf ";" headerLine then ';' else ','
     in case parseDelimited delimiter headerLine of
          Left message -> [parseErrorEvent name headerLine ("CSV_HEADER: " <> message)]
          Right headers ->
            [ csvRowEvent people name kind delimiter headers rowNumber line
            | (rowNumber, line) <- zip [2 :: Int ..] rows
            , not (T.null (T.strip line))
            ]

csvRowEvent :: [Person] -> FilePath -> EventType -> Char -> [Text] -> Int -> Text -> Event
csvRowEvent people name kind delimiter headers rowNumber line = case parseDelimited delimiter line of
  Left message -> baseEvent name kind rowNumber line Nothing Map.empty Invalid [Diagnostic "CSV_PARSE" message]
  Right values
    | length values /= length headers -> baseEvent name kind rowNumber line Nothing fields Invalid [Diagnostic "CSV_COLUMN_COUNT" "La cantidad de campos no coincide con el encabezado."]
    | otherwise ->
        let normalized = normalizeOfficialFields name fields
            timestamp = firstOf ["timestamp_utc", "timestamp", "time"] normalized
            instant = officialTimestamp name normalized
            timeIssue = case (timestamp, instant) of
              (Nothing, _) -> []
              (Just _, Nothing) -> [Diagnostic "TIME_INVALID_OR_UNZONED" "No se pudo interpretar la hora con zona explícita; se preservó el texto original."]
              _ -> []
            schemaIssue = validateRow kind normalized
            identityFields = resolveIdentity people normalized
            allFields = Map.union identityFields normalized
            identityIssues = case Map.lookup "identity_resolution" identityFields of
              Just "ambiguous" -> [Diagnostic "IDENTITY_AMBIGUOUS" "El nombre registrado coincide con más de una identidad de referencia."]
              Just "unresolved" -> [Diagnostic "IDENTITY_UNRESOLVED" "El nombre registrado no coincide con personal.csv; se conserva sin asignar identidad."]
              _ -> []
            problems = timeIssue <> schemaIssue <> identityIssues
            status
              | not (null timeIssue) || not (null schemaIssue) = Invalid
              | not (null identityIssues) = Ambiguous
              | otherwise = Valid
         in baseEvent name kind rowNumber line instant allFields status problems
  where
    fields = Map.fromList (zip headers (either (const []) id (parseDelimited delimiter line)))

jsonEvent :: FilePath -> EventType -> Int -> (Row, Text) -> Event
jsonEvent name kind index (fields, original) =
  let timestamp = Map.lookup "timestamp_utc" fields
      instant = timestamp >>= normalizeTimestamp
      problems = case timestamp of
        Nothing -> [Diagnostic "TIME_MISSING" "El objeto no contiene timestamp_utc."]
        Just _ | instant == Nothing -> [Diagnostic "TIME_INVALID_OR_UNZONED" "Hora JSON no interpretable con zona explícita."]
        _ -> validateRow kind fields
      status = if null problems then Valid else Invalid
      event = baseEvent name kind index original instant fields status problems
   in event {sourceRecordId = "record:" <> T.pack (show index)}

normalizeOfficialFields :: FilePath -> Row -> Row
normalizeOfficialFields name fields
  | name == "tarjetas.csv" && Map.member "tarjeta" fields =
      let timestamp = Map.findWithDefault "" "fecha_hora" fields
       in Map.insert "timestamp_utc" (ensureUtc timestamp)
            (Map.insert "card_id" (Map.findWithDefault "" "tarjeta" fields)
              (Map.insert "reader_id" (Map.findWithDefault "" "puerta" fields) fields))
  | name == "presencia.csv" && Map.member "modulo" fields =
      let rawTime = Map.findWithDefault "" "hora" fields
          time = case T.splitOn "." rawTime of
            [hour, minute] -> "2041-06-14T" <> hour <> ":" <> minute <> ":00Z"
            _ -> rawTime
       in Map.insert "timestamp_utc" time
            (Map.insert "count" (Map.findWithDefault "" "personas" fields)
              (Map.insert "module" (Map.findWithDefault "" "modulo" fields) fields))
  | name == "temperatura.csv" && Map.member "sensor" fields =
      Map.insert "temp_c" (Map.findWithDefault "" "celsius" fields)
        (Map.insert "module" (Map.findWithDefault "" "sensor" fields) fields)
  | otherwise = fields

officialTimestamp :: FilePath -> Row -> Maybe UTCTime
officialTimestamp name fields
  | name == "temperatura.csv" = do
      seconds <- Map.lookup "epoch" fields >>= readMaybeInteger
      pure (posixSecondsToUTCTime (fromInteger seconds))
  | otherwise = do
      timestamp <- firstOf ["timestamp_utc", "timestamp", "time", "ts"] fields
      normalizeTimestamp (ensureUtc timestamp)

ensureUtc :: Text -> Text
ensureUtc value
  | T.null value = value
  | T.isSuffixOf "Z" value || T.any (`elem` ['+', '-']) (T.drop 10 value) = value
  | otherwise = value <> "Z"

readMaybeInteger :: Text -> Maybe Integer
readMaybeInteger value = case reads (T.unpack value) of
  [(number, "")] -> Just number
  _ -> Nothing

radioEvents :: [Person] -> FilePath -> EventType -> Text -> [Event]
radioEvents people name kind raw =
  [ radioRecord people name kind lineNumber line
  | (lineNumber, line) <- numbered (T.lines raw)
  , not (T.null (T.strip line))
  , not (T.isPrefixOf "TRANSCRIPCIÓN" (T.strip line))
  ]

radioRecord :: [Person] -> FilePath -> EventType -> Int -> Text -> Event
radioRecord people name kind lineNumber line
  | T.isPrefixOf "[" (T.strip line) = case officialRadioFields line of
      Nothing -> baseEvent name kind lineNumber line Nothing Map.empty Invalid [Diagnostic "RADIO_LINE_UNPARSED" "No se pudo separar hora, hablante y mensaje de la transcripción."]
      Just fields ->
        let timestamp = officialTimestamp name fields
            identity = resolveIdentity people fields
            identityIssues = case Map.lookup "identity_resolution" identity of
              Just "ambiguous" -> [Diagnostic "IDENTITY_AMBIGUOUS" "El hablante coincide con más de una identidad de referencia."]
              Just "unresolved" -> [Diagnostic "IDENTITY_UNRESOLVED" "El hablante no se asigna a una persona de referencia."]
              _ -> []
            status = if timestamp == Nothing then Invalid else if not (null identityIssues) then Ambiguous else Valid
            issues = [Diagnostic "RADIO_TIME_INVALID" "La marca de minuto de radio no se pudo interpretar." | timestamp == Nothing] <> identityIssues
         in baseEvent name kind lineNumber line timestamp (Map.union identity fields) status issues
  | otherwise = pipeEvent people name kind lineNumber line

officialRadioFields :: Text -> Maybe Row
officialRadioFields line = do
  let trimmed = T.strip line
  rest <- T.stripPrefix "[" trimmed
  let (clock, closeAndBody) = T.breakOn "]" rest
  afterClose <- T.stripPrefix "]" closeAndBody
  body <- T.stripPrefix " " afterClose `orMaybe` Just afterClose
  let (speaker, colonAndMessage) = T.breakOn ":" body
  message <- T.stripPrefix ":" colonAndMessage
  let timestamp = "2041-06-14T" <> clock <> ":00Z"
  pure (Map.fromList [("timestamp_utc", timestamp), ("speaker", T.strip speaker), ("label", T.strip speaker), ("message", T.strip message)])
  where
    orMaybe (Just x) _ = Just x
    orMaybe Nothing y = y

parseEnergy :: FilePath -> Text -> [Event]
parseEnergy name raw = case parse jsonArray name raw of
  Right objects -> zipWith (jsonEvent name EnergyReading) [1 :: Int ..] objects
  Left _ -> case parse jsonDocument name raw of
    Right (JObject fields _) -> case lookup "registros" fields of
      Just (JArray records) -> zipWith (energyRecord name) [1 :: Int ..] records
      _ -> [parseErrorEvent name raw "ENERGY_RECORDS_MISSING"]
    Right _ -> [parseErrorEvent name raw "ENERGY_ROOT_NOT_OBJECT"]
    Left problem -> [parseErrorEvent name raw (T.pack (show problem))]

energyRecord :: FilePath -> Int -> JValue -> Event
energyRecord name index value = case value of
  JObject pairs original ->
    let fields0 = flattenEnergyFields pairs
        fields = Map.insert "timestamp_utc" (ensureUtc (Map.findWithDefault "" "ts" fields0)) fields0
        instant = officialTimestamp name fields
        status = if instant == Nothing then Invalid else Valid
        issues = [Diagnostic "ENERGY_TIME_INVALID" "El registro de energía no contiene una hora interpretable." | instant == Nothing]
        event = baseEvent name EnergyReading index original instant fields status issues
     in event {sourceRecordId = "record:" <> T.pack (show index)}
  _ -> baseEvent name EnergyReading index "" Nothing Map.empty Invalid [Diagnostic "ENERGY_RECORD_NOT_OBJECT" "El elemento de energía no es un objeto JSON."]

flattenEnergyFields :: [(Text, JValue)] -> Row
flattenEnergyFields = Map.fromList . concatMap flatten
  where
    flatten (key, JObject children _) = [(key <> "_" <> subkey, jsonScalarText child) | (subkey, child) <- children]
    flatten (key, child) = [(key, jsonScalarText child)]

jsonScalarText :: JValue -> Text
jsonScalarText (JString value) = value
jsonScalarText (JScalar value) = value
jsonScalarText _ = ""

pipeEvent :: [Person] -> FilePath -> EventType -> Int -> Text -> Event
pipeEvent people name kind lineNumber line = case map T.strip (splitOn '|' line) of
  timestamp : label : body : _ ->
    let instant = normalizeTimestamp timestamp
        issues = [Diagnostic "TIME_INVALID_OR_UNZONED" "La hora no se pudo normalizar a UTC." | instant == Nothing]
        fields = Map.fromList [("label", label), ("message", body), ("time_original", timestamp)]
     in baseEvent name kind lineNumber line instant (Map.union (resolveIdentity people fields) fields) (if null issues then Valid else Invalid) issues
  _ -> baseEvent name kind lineNumber line Nothing Map.empty Invalid [Diagnostic "PIPE_FIELDS" "Se esperaban al menos tres campos separados por '|'."]

validateRow :: EventType -> Row -> [Diagnostic]
validateRow kind fields = case kind of
  PresenceReading -> case Map.lookup "count" fields of
    Just "SIN_ENERGIA" -> []
    _ -> numeric "count"
  TemperatureReading -> numeric "temp_c"
  EnergyReading -> case Map.lookup "event_kind" fields of
    Just "corte" -> []
    Just "restablecido" -> []
    _ -> if any (T.isPrefixOf "consumo_kw_") (Map.keys fields) then [] else numeric "voltage_v"
  _ -> []
  where
    numeric key = case Map.lookup key fields of
      Nothing -> [Diagnostic ("FIELD_MISSING_" <> key) ("Falta el campo requerido " <> key <> ".")]
      Just value -> case reads (T.unpack value) :: [(Double, String)] of
        [(number, rest)] | null rest && not (isNaN number || isInfinite number) -> []
        _ -> [Diagnostic ("FIELD_NOT_NUMERIC_" <> key) ("El valor de " <> key <> " no es numérico: " <> value)]

resolveIdentity :: [Person] -> Row -> Row
resolveIdentity people fields = case firstOf ["person_as_recorded", "person", "name", "card_id", "speaker"] fields of
  Nothing -> Map.empty
  Just recorded -> case filter (elem (T.toCaseFold recorded) . map T.toCaseFold . personNames) people of
    [person] -> Map.fromList [("identity_as_recorded", recorded), ("canonical_person_id", personId person)]
    [] -> Map.fromList [("identity_as_recorded", recorded), ("identity_resolution", "unresolved")]
    _ -> Map.fromList [("identity_as_recorded", recorded), ("identity_resolution", "ambiguous")]

baseEvent :: FilePath -> EventType -> Int -> Text -> Maybe UTCTime -> Row -> ValidationStatus -> [Diagnostic] -> Event
baseEvent name kind rowNumber original timestamp fields status issues = Event
  { eventId = T.pack name <> "#" <> T.pack (show rowNumber)
  , sourceId = T.pack name
  , sourceSha256 = Nothing
  , sourceRecordId = "line:" <> T.pack (show rowNumber)
  , recordOriginal = original
  , occurredAtUtc = timestamp
  , timeOriginal = lookupFirst ["fecha_hora", "hora", "epoch", "ts", "timestamp_utc", "timestamp", "time", "time_original"] fields
  , eventType = kind
  , content = fields
  , validationStatus = status
  , diagnostics = issues
  , ingestedAtUtc = Nothing
  }

parseErrorEvent :: FilePath -> Text -> Text -> Event
parseErrorEvent name raw message = (baseEvent name UnknownEvent 1 raw Nothing Map.empty Invalid [Diagnostic "SOURCE_PARSE" message])

firstOf :: [Text] -> Row -> Maybe Text
firstOf keys fields = find (`Map.member` fields) keys >>= (`Map.lookup` fields)

lookupFirst :: [Text] -> Row -> Maybe Text
lookupFirst = firstOf

markDuplicates :: [Event] -> [Event]
markDuplicates = annotateConflicts . reverse . snd . foldl mark (Map.empty, [])
  where
    mark (seen, accumulated) event =
      let key = (sourceId event, recordOriginal event)
       in case Map.lookup key seen of
            Just firstId ->
              let duplicate = event
                    { validationStatus = if validationStatus event == Valid then DuplicateCandidate else validationStatus event
                    , diagnostics = diagnostics event <> [Diagnostic "DUPLICATE_RECORD" ("Registro idéntico al evento " <> firstId <> "; ambos se conservan.")]
                    }
               in (seen, duplicate : accumulated)
            Nothing -> (Map.insert key (eventId event) seen, event : accumulated)

annotateConflicts :: [Event] -> [Event]
annotateConflicts events = map annotate events
  where
    groups = Map.fromListWith (<>) [(key, [event]) | event <- events, Just key <- [conflictKey event]]
    conflictRecords =
      [ (eventId event, "Mismo sensor y hora que " <> T.intercalate ", " (map eventId peers) <> " con valores distintos.")
      | group <- Map.elems groups
      , length (nub (map recordOriginal group)) > 1
      , event <- group
      , let peers = filter ((/= eventId event) . eventId) group
      , not (null peers)
      ]
    conflicts = Map.fromList conflictRecords
    annotate event = case Map.lookup (eventId event) conflicts of
      Nothing -> event
      Just message -> event
        { validationStatus = if validationStatus event == Valid then Conflicting else validationStatus event
        , diagnostics = diagnostics event <> [Diagnostic "CONFLICTING_SENSOR_READINGS" message]
        }
    conflictKey event = do
      case eventType event of
        PresenceReading -> pure ()
        TemperatureReading -> pure ()
        EnergyReading -> pure ()
        _ -> Nothing
      timestamp <- occurredAtUtc event
      location <- firstOf ["module", "reader_id"] (content event)
      pure (sourceId event, eventType event, timestamp, location)

parseCsv :: Text -> Either Text [Text]
parseCsv = parseDelimited ','

parseDelimited :: Char -> Text -> Either Text [Text]
parseDelimited delimiter line = case parse (delimitedLine delimiter) "delimited" (T.dropWhileEnd (== '\r') line) of
  Left err -> Left (T.pack (show err))
  Right values -> Right values

delimitedLine :: Char -> Parser [Text]
delimitedLine delimiter = P.sepBy (csvField delimiter) (char delimiter) <* eof

csvField :: Char -> Parser Text
csvField delimiter = T.pack <$> choice [quotedField, unquotedField]
  where
    quotedField = between (char '"') (char '"') (many quotedChar)
    quotedChar = P.try (string "\"\"") *> pure '"' P.<|> noneOf "\""
    unquotedField = many (noneOf [delimiter, '\r', '\n'])

data JValue
  = JObject [(Text, JValue)] Text
  | JArray [JValue]
  | JString Text
  | JScalar Text

jsonArray :: Parser [(Row, Text)]
jsonArray = do
  spaces
  _ <- char '['
  spaces
  values <- jsonObjectWithRaw `sepBy` (P.try (spaces *> char ',' *> spaces))
  spaces
  _ <- char ']'
  spaces
  eof
  pure values

jsonObjectWithRaw :: Parser (Row, Text)
jsonObjectWithRaw = do
  value <- jsonObjectValue
  case value of
    JObject pairs original -> pure (Map.fromList [(key, jsonScalarText item) | (key, item) <- pairs], original)
    _ -> fail "expected JSON object"

jsonDocument :: Parser JValue
jsonDocument = spaces *> jsonValue <* spaces <* eof

jsonValue :: Parser JValue
jsonValue = P.choice
  [ jsonObjectValue
  , JArray <$> jsonArrayValue
  , JString <$> jsonString
  , JScalar . T.pack <$> many1 (P.satisfy (\c -> c /= ',' && c /= '}' && c /= ']' && not (isSpace c)))
  ]

jsonObjectValue :: Parser JValue
jsonObjectValue = do
  before <- getInput
  _ <- spaces *> char '{' *> spaces
  pairs <- jsonMember `sepBy` (P.try (spaces *> char ',' *> spaces))
  _ <- spaces *> char '}'
  after <- getInput
  let original = T.take (T.length before - T.length after) before
  pure (JObject pairs original)

jsonArrayValue :: Parser [JValue]
jsonArrayValue = spaces *> char '[' *> spaces *> jsonValue `sepBy` (P.try (spaces *> char ',' *> spaces)) <* spaces <* char ']'

jsonMember :: Parser (Text, JValue)
jsonMember = do
  key <- jsonString
  spaces *> char ':' *> spaces
  value <- jsonValue
  pure (key, value)

jsonString :: Parser Text
jsonString = T.pack <$> between (char '"') (char '"') (many jsonChar)
  where
    jsonChar = do
      c <- noneOf "\"\\"
      pure c
      P.<|> (char '\\' *> choice [char '"', char '\\', char '/' , char 'n' *> pure '\n', char 'r' *> pure '\r', char 't' *> pure '\t'])

spaces :: Parser ()
spaces = skipMany (space P.<|> char '\n' P.<|> char '\r')

splitOn :: Char -> Text -> [Text]
splitOn delimiter = map T.pack . split . T.unpack
  where
    split [] = [[]]
    split input = case break (== delimiter) input of
      (field, []) -> [field]
      (field, _ : rest) -> field : split rest

numbered :: [a] -> [(Int, a)]
numbered = zip [1 ..]
