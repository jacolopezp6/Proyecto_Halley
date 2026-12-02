{-# LANGUAGE OverloadedStrings #-}

module Main (main) where

import Control.Monad (unless)
import qualified Data.ByteString.Char8 as BS8
import qualified Data.Map.Strict as Map
import Data.Text (Text)
import qualified Data.Text as T
import Data.Time (UTCTime)
import Halley.Event
import Halley.Ingest (ingestDirectory)
import Halley.Sha256 (sha256Hex)
import System.Exit (exitFailure)

main :: IO ()
main = do
  check "UTC timestamp" (normalizeTimestamp "2042-07-12T03:00:00Z" /= Nothing)
  check "explicit offset" (normalizeTimestamp "2042-07-12T05:00:00+0200" == normalizeTimestamp "2042-07-12T03:00:00Z")
  check "ISO offset with colon" (normalizeTimestamp "2042-07-12T05:00:00+02:00" == normalizeTimestamp "2042-07-12T03:00:00Z")
  check "unzoned timestamp remains unknown" (normalizeTimestamp "2042-07-12T03:00:00" == (Nothing :: Maybe UTCTime))
  check "SHA-256 known vector" (sha256Hex (BS8.pack "abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
  events <- ingestDirectory "data/demo"
  check "all eight sources load" (length events == 26)
  let badPresence = findEvent "presencia.csv#3" events
  check "corrupt presence reading is invalid" (maybe False ((== Invalid) . validationStatus) badPresence)
  check "corrupt original is preserved" (maybe False ((== "2042-07-12T03:05:00Z,P3,dos") . recordOriginal) badPresence)
  let lukaRead = findEvent "tarjetas.csv#3" events
  check "alias Luka resolves without replacing recorded name" $
    maybe False (\event -> Map.lookup "canonical_person_id" (content event) == Just "PERS-021" && Map.lookup "person_as_recorded" (content event) == Just "Luka") lukaRead
  check "duplicate is reported without deletion" (maybe False ((== DuplicateCandidate) . validationStatus) (findEvent "tarjetas.csv#5" events))
  check "same-sensor disagreement is marked as conflict" (maybe False ((== Conflicting) . validationStatus) (findEvent "presencia.csv#5" events))
  let ordered = orderTimeline events
  check "timeline is ordered with dated records first" (allTimesOrdered ordered)
  let answerRecord = QueryAnswer "Q-1" "¿Qué sustenta la presencia en P3?" "Se observó un conteo de dos personas." "supported" ["presencia.csv#2"] ["El sensor registró el conteo correctamente."] ["El sensor no identifica personas."] "demo-v1"
      report = renderReportWithQueries events [answerRecord]
  check "report includes query evidence and limits" ("presencia.csv#2" `T.isInfixOf` report && "El sensor no identifica personas." `T.isInfixOf` report)
  let jsonl = renderJsonl events
  check "JSONL preserves malformed source record" ("\"record_original\":\"2042-07-12T03:05:00Z,P3,dos\"" `T.isInfixOf` jsonl)
  check "JSONL includes ingest time and source location" ("\"ingested_at_utc\":\"" `T.isInfixOf` jsonl && "\"location\":\"line:3\"" `T.isInfixOf` jsonl)
  check "JSON object original is preserved" $
    maybe False (T.isPrefixOf "{" . recordOriginal) (findEvent "energia.json#1" events)
  officialEvents <- ingestDirectory "../../data"
  check ("official data tree integrates all eight files (events: " <> show (length officialEvents) <> ")") (length officialEvents == 73)
  check "truncated official card record is retained as invalid" $
    maybe False ((== Invalid) . validationStatus) (findEvent "tarjetas.csv#8" officialEvents)
  check "official duplicate card record is retained" $
    maybe False ((== DuplicateCandidate) . validationStatus) (findEvent "tarjetas.csv#6" officialEvents)
  check "official Luka alias resolves to the card holder" $
    maybe False ((== Just "LP-04") . Map.lookup "canonical_person_id" . content) (findEvent "radio.txt#9" officialEvents)
  check "official epoch temperature is normalized" $
    maybe False ((/= Nothing) . occurredAtUtc) (findEvent "temperatura.csv#2" officialEvents)
  check "CRLF terminal rows in official references remain parseable" $
    all (maybe False ((== Valid) . validationStatus) . (`findEvent` officialEvents))
      ["estacion.csv#9", "personal.csv#7"]
  check "CRLF terminal rows in official readings remain parseable" $
    all (maybe False ((== Valid) . validationStatus) . (`findEvent` officialEvents))
      ["presencia.csv#16", "tarjetas.csv#15", "temperatura.csv#15"]
  check "source file hash accompanies evidence" $
    maybe False (maybe False ((== 64) . T.length) . sourceSha256) (findEvent "tarjetas.csv#2" officialEvents)
  demoWithLive <- ingestDirectory "../../tests/fixtures/member1-demo"
  check "durable Java live JSONL is merged into the Haskell timeline" (length demoWithLive == 29)
  check "live event source record, timestamp and hash are retained" $
    maybe False (\event -> eventType event == TemperatureReading && occurredAtUtc event /= Nothing && maybe False ((== 64) . T.length) (sourceSha256 event))
      (findEvent "LIVE-TEST-01" demoWithLive)
  putStrLn "All Halley-7 Haskell checks passed."

check :: String -> Bool -> IO ()
check label condition = unless condition $ do
  putStrLn ("FAIL: " <> label)
  exitFailure

findEvent :: Text -> [Event] -> Maybe Event
findEvent wanted = foldr (\event rest -> if eventId event == wanted then Just event else rest) Nothing

allTimesOrdered :: [Event] -> Bool
allTimesOrdered events = dates == (quickSort dates)
  where
    dates = [stamp | event <- events, Just stamp <- [occurredAtUtc event]]
    quickSort [] = []
    quickSort (x : xs) = quickSort [a | a <- xs, a < x] <> [x] <> quickSort [a | a <- xs, a >= x]
