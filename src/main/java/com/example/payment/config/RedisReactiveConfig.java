package com.example.payment.config;

import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.data.redis.connection.ReactiveRedisConnectionFactory;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;

/**
 * Reactive Redis config.
 *
 * Relies on Spring Boot's auto-configured redisConnectionFactory (Lettuce).
 * Provides ReactiveStringRedisTemplate if none exists.
 */
@Configuration/**
 * RedisReactiveConfig
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class RedisReactiveConfig {

    /**
     * Provide a ReactiveStringRedisTemplate only if none exists yet in the context.
     * Use the auto-configured bean named 'redisConnectionFactory' to avoid duplicate-factory issues.
     */
    @Bean
    @ConditionalOnMissingBean(ReactiveStringRedisTemplate.class)
    /**
     * reactiveStringRedisTemplate - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public ReactiveStringRedisTemplate reactiveStringRedisTemplate(
            @Qualifier("redisConnectionFactory") ReactiveRedisConnectionFactory factory) {
        return new ReactiveStringRedisTemplate(factory);
    }
}

