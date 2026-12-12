package org.micks.DiscGolfApplication;

import org.junit.jupiter.api.Test;
import org.micks.DiscGolfApplication.events.EventReminderScheduler;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.autoconfigure.actuate.observability.AutoConfigureObservability;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalManagementPort;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
		"spring.flyway.enabled=false",
		"db.name=mock-db",
		"db.host=localhost",
		"email.service.url=http://localhost",
		"management.server.port=0",
})
@AutoConfigureObservability
class ActuatorEndpointsTest {

	@MockitoBean
	private EventReminderScheduler eventReminderScheduler;

	@LocalServerPort
	private int serverPort;

	@LocalManagementPort
	private int managementPort;

	@Value("${management.server.address}")
	private String managementAddress;

	private final HttpClient http = HttpClient.newHttpClient();

	private HttpResponse<String> get(int port, String path) throws Exception {
		return http.send(HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + path)).build(),
				HttpResponse.BodyHandlers.ofString());
	}

	@Test
	void prometheusMetricsAreServedOnLocalhostManagementPortOnly() throws Exception {
		assertEquals("127.0.0.1", managementAddress);

		HttpResponse<String> metrics = get(managementPort, "/actuator/prometheus");
		assertEquals(200, metrics.statusCode());
		assertTrue(metrics.body().contains("jvm_memory_used_bytes{"));
		assertTrue(metrics.body().contains("application=\"disc-golf-service\""));

		assertEquals(404, get(serverPort, "/actuator/prometheus").statusCode());
	}
}
