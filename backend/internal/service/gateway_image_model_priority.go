package service

import "context"

// GetImageStudioModelPriority exposes the admin-configured ordered image model
// list to the gateway handler. It falls back to the built-in default when the
// setting service is unavailable or the value is unset.
func (s *OpenAIGatewayService) GetImageStudioModelPriority(ctx context.Context) []string {
	if s == nil || s.settingService == nil {
		return DefaultImageStudioModelPriority()
	}
	return s.settingService.GetImageStudioModelPriority(ctx)
}
