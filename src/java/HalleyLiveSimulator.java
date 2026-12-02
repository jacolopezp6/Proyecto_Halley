import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

/** Configurable synthetic sender for demonstrating the live C3 endpoint. */
public final class HalleyLiveSimulator {
    private HalleyLiveSimulator() {}

    public static void main(String[] args) throws Exception {
        URI endpoint = URI.create(args.length > 0 ? args[0] : "http://127.0.0.1:8082/v1/events");
        int count = args.length > 1 ? Integer.parseInt(args[1]) : 6;
        long intervalMs = args.length > 2 ? Long.parseLong(args[2]) : 500;
        if (count < 1 || intervalMs < 0) throw new IllegalArgumentException("count must be positive and interval_ms cannot be negative");
        HttpClient client = HttpClient.newHttpClient();
        for (int index = 0; index < count; index++) {
            Map<String, Object> content = switch (index % 3) {
                case 0 -> Map.of("card_id", "SIM-CARD-01", "reader_id", "P2", "person_as_recorded", "SIMULATED");
                case 1 -> Map.of("module", "COM", "count", 1 + index % 4);
                default -> Map.of("module", "T-ALM", "temp_c", -10.0 - index);
            };
            String type = switch (index % 3) { case 0 -> "card_read"; case 1 -> "presence_reading"; default -> "temperature_reading"; };
            String eventId = "live-" + UUID.randomUUID();
            Map<String,Object> event = new LinkedHashMap<>();
            event.put("event_id", eventId);
            event.put("event_type", type);
            event.put("occurred_at_utc", Instant.now().toString());
            event.put("source_id", "java-simulator");
            event.put("source_record_id", "simulator:" + index);
            event.put("record_original", HalleyLiveServer.Json.stringify(content));
            event.put("content", content);
            event.put("validation_status", "valid");
            event.put("schema_version", "1");
            HttpRequest request = HttpRequest.newBuilder(endpoint)
                .header("Content-Type", "application/json; charset=utf-8")
                .POST(HttpRequest.BodyPublishers.ofString(HalleyLiveServer.Json.stringify(event)))
                .build();
            HttpResponse<String> response = client.send(request, HttpResponse.BodyHandlers.ofString());
            System.out.println(response.statusCode() + " " + eventId + " " + response.body());
            if (response.statusCode() != 202 && response.statusCode() != 200)
                throw new IllegalStateException("Live event was not accepted: HTTP " + response.statusCode());
            if (index + 1 < count && intervalMs > 0) Thread.sleep(intervalMs);
        }
    }
}
