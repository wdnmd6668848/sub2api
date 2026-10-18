package service

import (
	"net/http"
	"strings"
)

// IsOpenAIImagesModelFallbackEligible reports whether an image generation
// failure is an upstream execution problem that justifies trying the next
// model in the admin-configured priority list.
//
// Request-scoped verdicts (content policy, moderation, malformed parameters)
// are deliberately excluded: replaying those on another model would burn
// quota without a chance of succeeding.
func IsOpenAIImagesModelFallbackEligible(err *OpenAIImagesUpstreamError) bool {
	if err == nil {
		return false
	}
	if IsOpenAIImagesRetryableUpstreamError(err) {
		return true
	}
	switch strings.ToLower(strings.TrimSpace(err.Code)) {
	case "upstream_text_reply",
		"image_generation_unavailable",
		"response_incomplete",
		"no_image_output",
		"upstream_timeout",
		"upstream_connection_error":
		return true
	}
	if err.StatusCode == http.StatusTooManyRequests ||
		err.StatusCode == http.StatusUnauthorized ||
		err.StatusCode == http.StatusForbidden ||
		err.StatusCode == http.StatusPaymentRequired {
		return true
	}
	return false
}
