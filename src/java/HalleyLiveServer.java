import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Local durable receiver for live card, presence and temperature events (C3). */
public final class HalleyLiveServer {
    private static final int MAX_BODY = 1_048_576;
    private final Path spool;
    private final Map<String, String> accepted = new ConcurrentHashMap<>();
    private final Object appendLock = new Object();
    private HttpServer server;
    private ExecutorService executor;

    HalleyLiveServer(Path spool) throws IOException {
        this.spool = spool.toAbsolutePath().normalize();
        Path parent = this.spool.getParent();
        if (parent != null) Files.createDirectories(parent);
        recoverIndex();
    }

    public static void main(String[] args) throws Exception {
        int port = args.length > 0 ? Integer.parseInt(args[0]) : 8082;
        Path path = Path.of(args.length > 1 ? args[1] : "../../data/live/events.jsonl");
        new HalleyLiveServer(path).start(port);
    }

    HttpServer start(int port) throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", port), 128);
        server.createContext("/health", exchange -> respond(exchange, 200, Map.of("status", "ok", "stored_events", accepted.size())));
        server.createContext("/v1/events", this::handleEvents);
        executor = Executors.newFixedThreadPool(Math.max(4, Runtime.getRuntime().availableProcessors()));
        server.setExecutor(executor);
        Runtime.getRuntime().addShutdownHook(new Thread(this::stop));
        server.start();
        System.out.println("Halley live receiver listening on http://127.0.0.1:" + server.getAddress().getPort());
        System.out.println("Durable append-only spool: " + spool);
        return server;
    }

    void stop() {
        if (server != null) server.stop(0);
        if (executor != null) executor.shutdownNow();
    }

    private void handleEvents(HttpExchange exchange) throws IOException {
        try (exchange) {
            if ("GET".equals(exchange.getRequestMethod())) {
                respond(exchange, 200, readAll());
                return;
            }
            if (!"POST".equals(exchange.getRequestMethod())) {
                respond(exchange, 405, error("method_not_allowed", "Use GET or POST."));
                return;
            }
            byte[] bytes = exchange.getRequestBody().readNBytes(MAX_BODY + 1);
            if (bytes.length > MAX_BODY) {
                respond(exchange, 413, error("payload_too_large", "Maximum event size is 1 MiB."));
                return;
            }
            String raw = new String(bytes, StandardCharsets.UTF_8);
            Map<String, Object> event;
            try {
                event = object(Json.parse(raw));
                validate(event);
            } catch (IllegalArgumentException ex) {
                respond(exchange, 422, error("invalid_event", ex.getMessage()));
                return;
            }
            String id = string(event.get("event_id"));
            String canonical = Json.stringify(new TreeMap<>(event));
            synchronized (appendLock) {
                String old = accepted.get(id);
                if (old != null) {
                    if (old.equals(canonical)) respond(exchange, 200, Map.of("event_id", id, "status", "already_accepted"));
                    else respond(exchange, 409, error("event_id_conflict", "This event_id was already used with different content."));
                    return;
                }
                Map<String, Object> stored = new LinkedHashMap<>(event);
                stored.putIfAbsent("ingested_at_utc", Instant.now().toString());
                byte[] line = (Json.stringify(stored) + "\n").getBytes(StandardCharsets.UTF_8);
                try (FileChannel channel = FileChannel.open(spool, StandardOpenOption.CREATE, StandardOpenOption.WRITE, StandardOpenOption.APPEND)) {
                    ByteBuffer buffer = ByteBuffer.wrap(line);
                    while (buffer.hasRemaining()) channel.write(buffer);
                    channel.force(true);
                } catch (IOException ex) {
                    respond(exchange, 503, error("spool_unavailable", "Event was not acknowledged; retry the same event_id."));
                    return;
                }
                accepted.put(id, canonical);
            }
            respond(exchange, 202, Map.of("event_id", id, "status", "accepted"));
        }
    }

    private void validate(Map<String, Object> event) {
        String id = requiredString(event, "event_id");
        if (id.length() > 200) throw new IllegalArgumentException("event_id is longer than 200 characters.");
        String type = requiredString(event, "event_type");
        if (!List.of("card_read", "presence_reading", "temperature_reading").contains(type))
            throw new IllegalArgumentException("event_type must be card_read, presence_reading or temperature_reading.");
        requiredString(event, "source_id");
        requiredString(event, "source_record_id");
        requiredString(event, "record_original");
        requiredString(event, "validation_status");
        if (!event.containsKey("content") || !(event.get("content") instanceof Map<?, ?> content))
            throw new IllegalArgumentException("content must be a JSON object.");
        String timestamp = requiredString(event, "occurred_at_utc");
        try { Instant.parse(timestamp); }
        catch (RuntimeException ex) { throw new IllegalArgumentException("occurred_at_utc must be an ISO-8601 UTC timestamp."); }
        if ("card_read".equals(type)) {
            requiredString(content, "card_id"); requiredString(content, "reader_id");
        } else if ("presence_reading".equals(type)) {
            requiredString(content, "module");
            if (!(content.get("count") instanceof Number) && !"SIN_ENERGIA".equals(content.get("count")))
                throw new IllegalArgumentException("presence count must be numeric or SIN_ENERGIA.");
        } else {
            requiredString(content, "module");
            if (!(content.get("temp_c") instanceof Number)) throw new IllegalArgumentException("temp_c must be numeric.");
        }
    }

    private List<Object> readAll() throws IOException {
        if (!Files.exists(spool)) return List.of();
        List<Object> result = new ArrayList<>();
        for (String line : Files.readAllLines(spool, StandardCharsets.UTF_8)) {
            if (!line.isBlank()) result.add(Json.parse(line));
        }
        return result;
    }

    private void recoverIndex() throws IOException {
        if (!Files.exists(spool)) return;
        for (String line : Files.readAllLines(spool, StandardCharsets.UTF_8)) {
            if (line.isBlank()) continue;
            try {
                Map<String, Object> event = object(Json.parse(line));
                String id = requiredString(event, "event_id");
                event.remove("ingested_at_utc");
                accepted.put(id, Json.stringify(new TreeMap<>(event)));
            } catch (IllegalArgumentException ignored) {
                // Keep the original bytes; a malformed tail is visible through GET and never deleted.
            }
        }
    }

    private static Map<String, Object> object(Object value) {
        if (!(value instanceof Map<?, ?> map)) throw new IllegalArgumentException("The request body must be a JSON object.");
        Map<String, Object> typed = new LinkedHashMap<>();
        map.forEach((key, item) -> typed.put(String.valueOf(key), item));
        return typed;
    }

    private static String requiredString(Map<?, ?> map, String key) {
        Object value = map.get(key);
        if (!(value instanceof String text) || text.isBlank()) throw new IllegalArgumentException(key + " must be a non-empty string.");
        return text;
    }

    private static String string(Object value) { return (String) value; }
    private static Map<String, Object> error(String code, String message) { return Map.of("code", code, "message", message); }

    private static void respond(HttpExchange exchange, int status, Object value) throws IOException {
        byte[] bytes = Json.stringify(value).getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json; charset=utf-8");
        exchange.getResponseHeaders().set("Cache-Control", "no-store");
        exchange.sendResponseHeaders(status, bytes.length);
        try (var body = exchange.getResponseBody()) { body.write(bytes); }
    }

    /** Small dependency-free JSON parser/encoder for the event envelope. */
    static final class Json {
        private final String source;
        private int at;
        private Json(String source) { this.source = source; }
        static Object parse(String source) {
            Json parser = new Json(source);
            Object value = parser.value();
            parser.space();
            if (parser.at != source.length()) throw parser.bad("Trailing characters.");
            return value;
        }
        static String stringify(Object value) {
            if (value == null) return "null";
            if (value instanceof String text) return quote(text);
            if (value instanceof Number || value instanceof Boolean) return value.toString();
            if (value instanceof Map<?, ?> map) {
                List<String> fields = new ArrayList<>();
                map.entrySet().stream().sorted((a,b) -> String.valueOf(a.getKey()).compareTo(String.valueOf(b.getKey())))
                    .forEach(entry -> fields.add(quote(String.valueOf(entry.getKey())) + ":" + stringify(entry.getValue())));
                return "{" + String.join(",", fields) + "}";
            }
            if (value instanceof Iterable<?> iterable) {
                List<String> items = new ArrayList<>();
                iterable.forEach(item -> items.add(stringify(item)));
                return "[" + String.join(",", items) + "]";
            }
            throw new IllegalArgumentException("Cannot encode JSON value " + value.getClass());
        }
        private Object value() {
            space(); if (at >= source.length()) throw bad("Unexpected end of JSON.");
            char c = source.charAt(at);
            if (c == '{') return objectValue();
            if (c == '[') return arrayValue();
            if (c == '"') return stringValue();
            if (c == 't' && word("true")) return true;
            if (c == 'f' && word("false")) return false;
            if (c == 'n' && word("null")) return null;
            return numberValue();
        }
        private Map<String,Object> objectValue() {
            at++; space(); Map<String,Object> result = new LinkedHashMap<>();
            if (take('}')) return result;
            do { space(); if (at >= source.length() || source.charAt(at) != '"') throw bad("Expected object key.");
                String key = stringValue(); space(); expect(':'); Object val = value();
                if (result.putIfAbsent(key, val) != null) throw bad("Duplicate object key: " + key);
                space(); if (take('}')) return result; expect(',');
            } while (true);
        }
        private List<Object> arrayValue() {
            at++; space(); List<Object> result = new ArrayList<>();
            if (take(']')) return result;
            do { result.add(value()); space(); if (take(']')) return result; expect(','); } while (true);
        }
        private String stringValue() {
            expect('"'); StringBuilder out = new StringBuilder();
            while (at < source.length()) {
                char c = source.charAt(at++);
                if (c == '"') return out.toString();
                if (c < 0x20) throw bad("Control character in string.");
                if (c != '\\') { out.append(c); continue; }
                if (at >= source.length()) throw bad("Incomplete escape.");
                char e = source.charAt(at++);
                switch (e) {
                    case '"', '\\', '/' -> out.append(e); case 'b' -> out.append('\b'); case 'f' -> out.append('\f');
                    case 'n' -> out.append('\n'); case 'r' -> out.append('\r'); case 't' -> out.append('\t');
                    case 'u' -> { if (at + 4 > source.length()) throw bad("Incomplete unicode escape.");
                        try { out.append((char) Integer.parseInt(source.substring(at, at + 4), 16)); }
                        catch (NumberFormatException ex) { throw bad("Invalid unicode escape."); } at += 4; }
                    default -> throw bad("Invalid string escape.");
                }
            }
            throw bad("Unclosed string.");
        }
        private Number numberValue() {
            int start = at;
            if (take('-')) { /* sign */ }
            while (at < source.length() && Character.isDigit(source.charAt(at))) at++;
            if (take('.')) while (at < source.length() && Character.isDigit(source.charAt(at))) at++;
            if (at < source.length() && (source.charAt(at) == 'e' || source.charAt(at) == 'E')) {
                at++; if (at < source.length() && (source.charAt(at) == '+' || source.charAt(at) == '-')) at++;
                while (at < source.length() && Character.isDigit(source.charAt(at))) at++;
            }
            if (start == at) throw bad("Expected JSON value.");
            String token = source.substring(start, at);
            try { return token.contains(".") || token.contains("e") || token.contains("E") ? Double.parseDouble(token) : Long.parseLong(token); }
            catch (NumberFormatException ex) { throw bad("Invalid number."); }
        }
        private boolean word(String word) { if (source.startsWith(word, at)) { at += word.length(); return true; } return false; }
        private void space() { while (at < source.length() && Character.isWhitespace(source.charAt(at))) at++; }
        private boolean take(char expected) { if (at < source.length() && source.charAt(at) == expected) { at++; return true; } return false; }
        private void expect(char expected) { if (!take(expected)) throw bad("Expected '" + expected + "'."); }
        private IllegalArgumentException bad(String message) { return new IllegalArgumentException(message + " At JSON character " + at + "."); }
        private static String quote(String text) {
            StringBuilder out = new StringBuilder("\"");
            for (char c : text.toCharArray()) switch (c) {
                case '"' -> out.append("\\\""); case '\\' -> out.append("\\\\"); case '\n' -> out.append("\\n");
                case '\r' -> out.append("\\r"); case '\t' -> out.append("\\t");
                default -> { if (c < 0x20) out.append(String.format("\\u%04x", (int)c)); else out.append(c); }
            }
            return out.append('"').toString();
        }
    }
}
