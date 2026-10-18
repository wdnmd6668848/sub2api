package service

import (
	"net/http"
	"testing"

	"github.com/stretchr/testify/require"
)

func TestNormalizeImageStudioModelPriority(t *testing.T) {
	got := NormalizeImageStudioModelPriority([]string{
		"  GPT-Image-2.5 ",
		"gpt-image-2.5", // duplicate after normalization
		"",
		"gpt-image-2",
		"not-a-model",
		"grok-imagine",
	})
	require.Equal(t, []string{"gpt-image-2.5", "gpt-image-2", "grok-imagine"}, got)
}

func TestParseImageStudioModelPriority(t *testing.T) {
	require.Equal(t, []string{"gpt-image-2.5", "gpt-image-2"}, ParseImageStudioModelPriority(`["gpt-image-2.5","gpt-image-2"]`))
	require.Equal(t, DefaultImageStudioModelPriority(), ParseImageStudioModelPriority(""))
	require.Equal(t, DefaultImageStudioModelPriority(), ParseImageStudioModelPriority("not json"))
	require.Equal(t, DefaultImageStudioModelPriority(), ParseImageStudioModelPriority(`[]`))
	require.Equal(t, DefaultImageStudioModelPriority(), ParseImageStudioModelPriority(`["nonsense"]`))
}

func TestIsOpenAIImagesModelFallbackEligible(t *testing.T) {
	// Upstream execution problems must fall over to the next model.
	require.True(t, IsOpenAIImagesModelFallbackEligible(&OpenAIImagesUpstreamError{
		StatusCode: http.StatusBadRequest,
		Code:       "upstream_text_reply",
	}))
	require.True(t, IsOpenAIImagesModelFallbackEligible(&OpenAIImagesUpstreamError{
		StatusCode: http.StatusBadGateway,
	}))
	require.True(t, IsOpenAIImagesModelFallbackEligible(&OpenAIImagesUpstreamError{
		StatusCode: http.StatusTooManyRequests,
	}))

	// Request-scoped verdicts must NOT be replayed on another model.
	require.False(t, IsOpenAIImagesModelFallbackEligible(&OpenAIImagesUpstreamError{
		StatusCode: http.StatusBadRequest,
		Code:       "content_policy_violation",
	}))
	require.False(t, IsOpenAIImagesModelFallbackEligible(&OpenAIImagesUpstreamError{
		StatusCode: http.StatusBadRequest,
		Code:       "invalid_value",
	}))
	require.False(t, IsOpenAIImagesModelFallbackEligible(nil))
}
