package com.example.payment.model;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.*; // Ensure this import is present

import java.math.BigDecimal;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder(toBuilder = true) // <-- FIX: Explicitly enable toBuilder
@JsonInclude(JsonInclude.Include.NON_NULL)/**
 * PaymentResponse
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PaymentResponse {
    private boolean success;
    private String transactionId;   // internal transaction id (our DB)
    private String gatewayTxnId;    // external provider transaction id
    private String status;          // eg. AUTHORIZED, CAPTURED, FAILED, IN_PROGRESS
    private BigDecimal amount;
    private String errorCode;
    private String errorMessage;
    private boolean inProgress;

    private static final ObjectMapper MAPPER = new ObjectMapper();

    /**
     * success - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public static PaymentResponse success(String gatewayTxnId, BigDecimal amount) {
        return PaymentResponse.builder()
                .success(true)
                .gatewayTxnId(gatewayTxnId)
                .status("SUCCESS")
                .amount(amount)
                .inProgress(false)
                .build();
    }

    /**
     * failed - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public static PaymentResponse failed(String message) {
        return PaymentResponse.builder()
                .success(false)
                .status("FAILED")
                .errorMessage(message)
                .inProgress(false)
                .build();
    }

    /**
     * inProgress - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public static PaymentResponse inProgress(String message) {
        return PaymentResponse.builder()
                .success(false)
                .status("IN_PROGRESS")
                .errorMessage(message)
                .inProgress(true)
                .build();
    }

    /**
     * toJson - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public static String toJson(PaymentResponse r) {
        try {
            return MAPPER.writeValueAsString(r);
        } catch (Exception e) {
            return "{}";
        }
    }

    /**
     * fromJson - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public static PaymentResponse fromJson(String json) {
        try {
            return MAPPER.readValue(json, PaymentResponse.class);
        } catch (Exception e) {
            throw new RuntimeException("Failed to parse PaymentResponse JSON", e);
        }
    }
}
