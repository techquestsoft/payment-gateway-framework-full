package com.example.payment.config;

import io.r2dbc.spi.ConnectionFactory;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.r2dbc.core.R2dbcEntityTemplate;

/**
 * Database configuration helpers.
 *
 * <p>Exposes an {@link R2dbcEntityTemplate} bean to be used where direct R2DBC template operations
 * (insert/find/update) are required. Using {@code R2dbcEntityTemplate} is helpful when you need
 * deterministic insert/update semantics (e.g. avoid subtle save() semantics with entities).
 */
@Configuration/**
 * DatabaseConfig
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class DatabaseConfig {

    /**
     * Create a {@link R2dbcEntityTemplate} backed by the provided R2DBC {@link ConnectionFactory}.
     *
     * @param connectionFactory the R2DBC ConnectionFactory (auto-configured by Spring Boot when r2dbc is on the classpath)
     * @return configured R2dbcEntityTemplate
     */
    @Bean
    /**
     * r2dbcEntityTemplate - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public R2dbcEntityTemplate r2dbcEntityTemplate(ConnectionFactory connectionFactory) {
        return new R2dbcEntityTemplate(connectionFactory);
    }
}

