package com.example.payment.gateway;

import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import reactor.core.publisher.Mono;

/**
 * Adapter interface for payment gateways.
 * Implementations must be non-blocking and return a Mono<PaymentResponse>.
 */
public interface PaymentGateway {
    /**
     * Logical gateway id used by requests (e.g. "stripe").
     */
    String gatewayId();

    /**
     * Execute a payment operation.
     *
     * Implementations should:
     * - return a Mono that emits a PaymentResponse on success
     * - return Mono.error(...) for unrecoverable errors
     * - avoid blocking calls
     */
    Mono<PaymentResponse> execute(PaymentRequest request);
}
