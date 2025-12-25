package com.example.payment.gateway.impl;

import com.example.payment.gateway.PaymentGateway;
import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import io.github.resilience4j.reactor.circuitbreaker.operator.CircuitBreakerOperator;
import io.github.resilience4j.circuitbreaker.CircuitBreakerRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.reactive.function.client.ClientResponse;
import reactor.core.publisher.Mono;
import reactor.util.retry.Retry;

import java.time.Duration;

@Component/**
 * StripeGateway
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class StripeGateway implements PaymentGateway {
    private static final Logger logger = LoggerFactory.getLogger(StripeGateway.class);

    private final WebClient webClient;
    private final io.github.resilience4j.circuitbreaker.CircuitBreaker circuitBreaker;
    private final String apiKey;

    /**
     * StripeGateway - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public StripeGateway(WebClient.Builder webClientBuilder,
                         CircuitBreakerRegistry cbRegistry,
                         @Value("${gateways.stripe.base-url:https://api.stripe.com}") String baseUrl,
                         @Value("${gateways.stripe.api-key:sk_test_xxx}") String apiKey) {
        this.apiKey = apiKey;
        this.webClient = webClientBuilder
                .baseUrl(baseUrl)
                .defaultHeader("Accept", MediaType.APPLICATION_JSON_VALUE)
                .build();
        this.circuitBreaker = cbRegistry.circuitBreaker("stripe-gateway");
    }

    @Override
    /**
     * gatewayId - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public String gatewayId() {
        return "stripe";
    }

    @Override
    /**
     * execute - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<PaymentResponse> execute(PaymentRequest request) {
        String path = "/v1/payment_intents";

        return webClient.post()
                .uri(path)
                .headers(h -> {
                    h.setBearerAuth(apiKey);
                    if (request.getIdempotencyKey() != null && !request.getIdempotencyKey().isBlank()) {
                        h.set("Idempotency-Key", request.getIdempotencyKey());
                    }
                })
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .bodyValue(buildStripeForm(request))
                .exchangeToMono(response -> mapStripeResponse(response, request))
                .timeout(Duration.ofSeconds(10))
                .transformDeferred(CircuitBreakerOperator.of(circuitBreaker))
                .retryWhen(Retry.backoff(2, Duration.ofMillis(300))
                        .filter(throwable -> !(throwable instanceof io.github.resilience4j.circuitbreaker.CallNotPermittedException)))
                .onErrorResume(ex -> {
                    logger.warn("Stripe gateway error: {}", ex.toString());
                    return Mono.just(PaymentResponse.failed("Stripe error: " + ex.getMessage()));
                });
    }

    /**
     * mapStripeResponse - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    private Mono<PaymentResponse> mapStripeResponse(ClientResponse response, PaymentRequest request) {
        HttpStatus status = response.statusCode();
        if (status.is2xxSuccessful()) {
            // For demo we read the body as string; production should map to proper DTO
            return response.bodyToMono(String.class)
                    .map(body -> {
                        logger.debug("Stripe response body: {}", body);
                        // parse gateway txn id from body if available; here mock
                        return PaymentResponse.success("stripe_txn_demo_" + System.currentTimeMillis(), request.getAmount());
                    });
        } else {
            return response.bodyToMono(String.class)
                    .defaultIfEmpty("")
                    .flatMap(body -> {
                        String msg = String.format("Stripe returned %s: %s", status.value(), body);
                        logger.warn(msg);
                        return Mono.just(PaymentResponse.failed(msg));
                    });
        }
    }

    /**
     * buildStripeForm - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    private String buildStripeForm(PaymentRequest request) {
        StringBuilder sb = new StringBuilder();
        long amountCents = request.getAmount() != null ? request.getAmount().multiply(java.math.BigDecimal.valueOf(100)).longValue() : 0L;
        sb.append("amount=").append(amountCents);
        sb.append("&currency=").append(request.getCurrency() == null ? "usd" : encode(request.getCurrency().toLowerCase()));
        if (request.getMetadata() != null) {
            request.getMetadata().forEach((k, v) -> {
                sb.append("&metadata[").append(encode(k)).append("]=").append(encode(v));
            });
        }
        return sb.toString();
    }

    /**
     * encode - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    private String encode(String s) {
        try {
            return java.net.URLEncoder.encode(s, java.nio.charset.StandardCharsets.UTF_8.toString());
        } catch (Exception e) {
            return s;
        }
    }
}

