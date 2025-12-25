package com.example.payment.gateway;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import javax.annotation.PostConstruct;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import java.util.stream.Collectors;

@Component/**
 * GatewayRegistry
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class GatewayRegistry {
    private static final Logger log = LoggerFactory.getLogger(GatewayRegistry.class);
    private final Map<String, PaymentGateway> registry;

    /**
     * GatewayRegistry - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public GatewayRegistry(Map<String, PaymentGateway> gatewaysByBeanName) {
        Map<String, PaymentGateway> map = new HashMap<>();
        for (PaymentGateway gw : gatewaysByBeanName.values()) {
            String id = gw.gatewayId();
            if (id == null || id.isBlank()) {
                throw new IllegalStateException("PaymentGateway " + gw.getClass().getName() + " returned null/empty gatewayId()");
            }
            if (map.containsKey(id)) {
                throw new IllegalStateException("Duplicate gatewayId: " + id + " (classes: " + map.get(id).getClass().getName() + " and " + gw.getClass().getName() + ")");
            }
            map.put(id, gw);
        }
        this.registry = Collections.unmodifiableMap(map);
    }

    @PostConstruct
    /**
     * log - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public void log() {
        String ids = registry.keySet().stream().sorted().collect(Collectors.joining(", "));
        log.info("GatewayRegistry initialized. Gateways: {}", ids);
    }

    /**
     * get - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public PaymentGateway get(String id) {
        PaymentGateway gw = registry.get(id);
        if (gw == null) {
            throw new GatewayNotFoundException("Gateway not found: " + id);
        }
        return gw;
    }
}

