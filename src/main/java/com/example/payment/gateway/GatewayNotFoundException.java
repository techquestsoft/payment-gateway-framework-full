package com.example.payment.gateway;
/**

 * GatewayNotFoundException

 *

 * <p>Class-level documentation (added automatically).

 * Responsibilities:

 * - Describe purpose of the class here.

 *</p>

 */

public class GatewayNotFoundException extends RuntimeException {
    /**
     * GatewayNotFoundException - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public GatewayNotFoundException(String message) {
        super(message);
    }
}

