package com.example.payment.mock;

import com.github.tomakehurst.wiremock.WireMockServer;
import com.github.tomakehurst.wiremock.client.WireMock;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import static com.github.tomakehurst.wiremock.client.WireMock.*;

@Component
@Profile("mock-stripe")/**
 * StripeMockServer
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class StripeMockServer implements CommandLineRunner {

    @Override
    /**
     * run - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public void run(String... args) {
        WireMockServer server = new WireMockServer(9999);
        server.start();

        WireMock.configureFor("localhost", 9999);

        // Mock for Stripe payment_intents
        server.stubFor(post(urlEqualTo("/v1/payment_intents"))
                .willReturn(aResponse()
                        .withStatus(200)
                        .withHeader("Content-Type", "application/json")
                        .withBody("{\"id\":\"pi_12345\",\"status\":\"succeeded\",\"amount\":1000}")));

        System.out.println("✅ Mock Stripe server running at http://localhost:9999/v1/payment_intents");
    }
}

