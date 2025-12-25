package com.example.payment.model;

import com.example.payment.gateway.GatewayOperation;
import com.fasterxml.jackson.annotation.JsonInclude;
import lombok.*;

import javax.validation.constraints.DecimalMin;
import javax.validation.constraints.NotBlank;
import javax.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.Map;

/**
 * Incoming payment request from clients.
 */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
@JsonInclude(JsonInclude.Include.NON_NULL)/**
 * PaymentRequest
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PaymentRequest {
    @NotBlank(message = "gatewayId is required")
    private String gatewayId;

    @NotNull(message = "operation is required")
    private GatewayOperation operation;

    @DecimalMin(value = "0.0", inclusive = false, message = "amount must be > 0")
    private BigDecimal amount;

    @NotBlank(message = "currency is required")
    private String currency;

    /**
     * Payment method details (e.g. token, last4, type). Avoid storing full PAN here.
     */
    private Map<String, String> paymentMethod;

    /**
     * Client-provided idempotency key. Optional but highly recommended.
     */
    private String idempotencyKey;

    /**
     * Whether client prefers async processing.
     */
    private boolean async;

    /**
     * Free-form metadata map
     */
    private Map<String, String> metadata;
}

