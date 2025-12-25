package com.example.payment.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.reactive.function.client.ExchangeStrategies;
import org.springframework.web.reactive.function.client.WebClient;

/**
 * WebClient configuration used by gateway clients.
 *
 * <p>Configures {@link WebClient.Builder} with an increased in-memory buffer for JSON payloads so
 * larger responses won't fail with "Exceeded size" errors. The value is overridable via
 * {@code paymentclient.max-in-memory-size} property.
 */
@Configuration/**
 * WebClientConfig
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class WebClientConfig {

    @Value("${paymentclient.max-in-memory-size:2097152}")
    private int maxInMemorySize;

    /**
     * Provides a pre-configured {@link WebClient.Builder} for injection into HTTP gateway clients.
     *
     * @return a WebClient.Builder with custom exchange strategies
     */
    @Bean
    /**
     * webClientBuilder - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public WebClient.Builder webClientBuilder() {
        ExchangeStrategies strategies = ExchangeStrategies.builder()
                .codecs(configurer -> configurer.defaultCodecs().maxInMemorySize(maxInMemorySize))
                .build();
        return WebClient.builder().exchangeStrategies(strategies);
    }
}

