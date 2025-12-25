package com.example.payment.client;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.core.publisher.Mono;
import java.util.Map;

/**
 * Lightweight PayPal HTTP client wrapper used by the PayPal gateway adapter.
 *
 * <p>Provides minimal methods for creating orders, capturing orders and fetching OAuth tokens.
 * For production usage implement proper OAuth token caching, error handling and DTO mapping.
 */
@Component/**
 * PayPalClient
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PayPalClient {
    private final WebClient webClient;
    private final String clientId;
    private final String clientSecret;

    /**
     * PayPalClient - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public PayPalClient(@Value("${payment.gateways.paypal.base-url:http://localhost:12112}") String baseUrl,
                        @Value("${payment.gateways.paypal.client-id:client}") String clientId,
                        @Value("${payment.gateways.paypal.client-secret:secret}") String clientSecret,
                        WebClient.Builder builder) {
        this.clientId = clientId;
        this.clientSecret = clientSecret;
        this.webClient = builder.baseUrl(baseUrl).build();
    }

    /**
     * Create an order.
     *
     * @param payload map representing the create-order request body
     * @param accessToken OAuth access token
     * @return response as Map
     */
    public Mono<Map> createOrder(Map<String,Object> payload, String accessToken) {
        return webClient.post()
                .uri("/v2/checkout/orders")
                .header("Authorization", "Bearer " + accessToken)
                .contentType(MediaType.APPLICATION_JSON)
                .bodyValue(payload)
                .retrieve()
                .bodyToMono(Map.class);
    }

    /**
     * Capture an order.
     *
     * @param orderId order id
     * @param accessToken OAuth access token
     * @return response as Map
     */
    public Mono<Map> captureOrder(String orderId, String accessToken) {
        return webClient.post()
                .uri("/v2/checkout/orders/{id}/capture", orderId)
                .header("Authorization", "Bearer " + accessToken)
                .retrieve()
                .bodyToMono(Map.class);
    }

    /**
     * Retrieve an access token (OAuth client credentials).
     * <p>Note: in production you must POST form-encoded client_id/secret and cache tokens until expiry.
     *
     * @return token response as Map
     */
    public Mono<Map> getAccessToken() {
        return webClient.post()
                .uri("/v1/oauth2/token")
                .bodyValue("grant_type=client_credentials")
                .retrieve()
                .bodyToMono(Map.class);
    }
}

