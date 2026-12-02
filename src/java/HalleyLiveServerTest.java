import com.sun.net.httpserver.HttpServer;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

/** Dependency-free integration checks for durability, validation and concurrency. */
public final class HalleyLiveServerTest {
    public static void main(String[] args) throws Exception {
        Path temp = Files.createTempDirectory("halley-live-test");
        Path spool = temp.resolve("events.jsonl");
        HttpClient client = HttpClient.newHttpClient();
        Map<String,Object> stableEvent = event("stable-id", 0);
        String stableBody = HalleyLiveServer.Json.stringify(stableEvent);
        int eventCount = 16;
        try (var pool = Executors.newFixedThreadPool(8)) {
            HalleyLiveServer firstService = new HalleyLiveServer(spool);
            HttpServer server = firstService.start(0);
            URI endpoint = URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/v1/events");
            URI health = URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/health");
            HttpResponse<String> healthResponse = client.send(HttpRequest.newBuilder(health).GET().build(), HttpResponse.BodyHandlers.ofString());
            require(healthResponse.statusCode() == 200 && healthResponse.body().contains("\"status\":\"ok\""), "health endpoint did not return a complete response");
            List<Future<Integer>> sends = new ArrayList<>();
            for (int i = 0; i < eventCount; i++) {
                final int index = i;
                sends.add(pool.submit(() -> post(client, endpoint, HalleyLiveServer.Json.stringify(event("concurrent-" + index, index))).statusCode()));
            }
            for (Future<Integer> send : sends) require(send.get() == 202, "concurrent event was not accepted");
            require(post(client, endpoint, stableBody).statusCode() == 202, "first idempotent event was not accepted");
            require(post(client, endpoint, stableBody).statusCode() == 200, "identical retry was not idempotent");
            Map<String,Object> changed = event("stable-id", 99);
            require(post(client, endpoint, HalleyLiveServer.Json.stringify(changed)).statusCode() == 409, "event ID conflict was not rejected");
            require(Files.readAllLines(spool).size() == eventCount + 1, "spool lost or duplicated a write");
            HttpResponse<String> liveFeed = client.send(HttpRequest.newBuilder(endpoint).GET().build(), HttpResponse.BodyHandlers.ofString());
            Object listedEvents = HalleyLiveServer.Json.parse(liveFeed.body());
            require(liveFeed.statusCode() == 200 && listedEvents instanceof List<?> listed && listed.size() == eventCount + 1,
                "live event feed did not expose the durable spool");
            firstService.stop();

            HalleyLiveServer recoveredService = new HalleyLiveServer(spool);
            HttpServer recovered = recoveredService.start(0);
            URI recoveredEndpoint = URI.create("http://127.0.0.1:" + recovered.getAddress().getPort() + "/v1/events");
            require(post(client, recoveredEndpoint, stableBody).statusCode() == 200, "restart did not recover the idempotency index");
            recoveredService.stop();
        }
        System.out.println("Java C3 checks passed: concurrent writes, durable spool, retry, conflict and restart recovery.");
    }

    private static HttpResponse<String> post(HttpClient client, URI endpoint, String body) throws Exception {
        return client.send(HttpRequest.newBuilder(endpoint).header("Content-Type", "application/json")
            .POST(HttpRequest.BodyPublishers.ofString(body)).build(), HttpResponse.BodyHandlers.ofString());
    }

    private static Map<String,Object> event(String id, int count) {
        Map<String,Object> item = new LinkedHashMap<>();
        item.put("event_id", id); item.put("event_type", "presence_reading");
        item.put("occurred_at_utc", Instant.parse("2041-06-14T02:20:00Z").toString());
        item.put("source_id", "java-test"); item.put("source_record_id", id);
        item.put("record_original", "test raw " + count);
        item.put("content", Map.of("module", "COM", "count", count));
        item.put("validation_status", "valid"); item.put("schema_version", "1");
        return item;
    }

    private static void require(boolean condition, String message) {
        if (!condition) throw new AssertionError(message);
    }
}
