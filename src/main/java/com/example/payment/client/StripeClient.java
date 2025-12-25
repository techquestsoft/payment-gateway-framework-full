package com.example.payment.client;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.core.publisher.Mono;
import java.util.Map;

/**
 * Lightweight Stripe HTTP client wrapper used by the Stripe gateway adapter.
 *
 * <p>This is intentionally minimal — it demonstrates how to call Stripe endpoints using a reactive
 * {@link WebClient}. In production ensure you follow Stripe's recommended flows (PaymentIntent,
 * tokenization, idempotency headers, PCI compliance).
 */
@Component/**
 * StripeClient
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class StripeClient {
    private final WebClient webClient;
    private final String apiKey;

    /**
     * StripeClient - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public StripeClient(@Value("${payment.gateways.stripe.base-url:http://localhost:12111}") String baseUrl,
                        @Value("${payment.gateways.stripe.api-key:sk_test_xxx}") String apiKey,
                        WebClient.Builder builder) {
        this.apiKey = apiKey;
        this.webClient = builder.baseUrl(baseUrl).build();
    }

    /**
     * Create a payment intent at Stripe.
     *
     * @param payload arbitrary payload map (form-encoded JSON/body mapping depends on your adapter)
     * @return Mono resolving to Stripe's response as a Map
     */
    public Mono<Map> createPaymentIntent(Map<String,Object> payload) {
        return webClient.post()
                .uri("/v1/payment_intents")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + apiKey)
                .bodyValue(payload)
                .retrieve()
                .bodyToMono(Map.class);
    }

    /**
     * Capture a payment intent.
     *
     * @param paymentIntentId Stripe payment intent id
     * @return Mono resolving to Stripe's response as a Map
     */
    public Mono<Map> capture(String paymentIntentId) {
        return webClient.post()
                .uri("/v1/payment_intents/{id}/capture", paymentIntentId)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + apiKey)
                .retrieve()
                .bodyToMono(Map.class);
    }
}

