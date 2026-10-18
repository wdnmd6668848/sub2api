package service

import (
	"context"
	"encoding/json"
	"errors"
	"strings"
)

// DefaultImageStudioModelPriority is used when the admin has not configured an
// explicit order. gpt-image-2.5 is preferred as the newer model; gpt-image-2
// remains the broadly compatible fallback.
func DefaultImageStudioModelPriority() []string {
	return []string{"gpt-image-2.5", "gpt-image-2"}
}

// ParseImageStudioModelPriority decodes the persisted JSON array, dropping
// unsupported entries and duplicates while preserving admin order. Invalid or
// empty values fall back to the built-in default so the studio stays usable.
func ParseImageStudioModelPriority(raw string) []string {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return DefaultImageStudioModelPriority()
	}
	var models []string
	if err := json.Unmarshal([]byte(raw), &models); err != nil {
		return DefaultImageStudioModelPriority()
	}
	normalized := NormalizeImageStudioModelPriority(models)
	if len(normalized) == 0 {
		return DefaultImageStudioModelPriority()
	}
	return normalized
}

// NormalizeImageStudioModelPriority trims, filters, and de-duplicates an
// ordered image model list without changing the relative order.
func NormalizeImageStudioModelPriority(models []string) []string {
	out := make([]string, 0, len(models))
	seen := make(map[string]struct{}, len(models))
	for _, model := range models {
		model = strings.ToLower(strings.TrimSpace(model))
		if model == "" || (!IsGPTImageGenerationModel(model) && !isGrokImageGenerationModel(model)) {
			continue
		}
		if _, exists := seen[model]; exists {
			continue
		}
		seen[model] = struct{}{}
		out = append(out, model)
	}
	return out
}

// GetImageStudioModelPriority returns the admin-configured ordered model list
// for the user-facing image studio.
func (s *SettingService) GetImageStudioModelPriority(ctx context.Context) []string {
	if s == nil || s.settingRepo == nil {
		return DefaultImageStudioModelPriority()
	}
	value, err := s.settingRepo.GetValue(ctx, SettingKeyImageStudioModelPriority)
	if err != nil {
		if !errors.Is(err, ErrSettingNotFound) {
			// A storage failure should not take the studio down; fall back to
			// the deterministic default order.
			return DefaultImageStudioModelPriority()
		}
		return DefaultImageStudioModelPriority()
	}
	return ParseImageStudioModelPriority(value)
}
