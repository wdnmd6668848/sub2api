package service

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/Wei-Shaw/sub2api/internal/pkg/ctxkey"
	"github.com/gin-gonic/gin"
)

const (
	videoResultCacheLimit   = 2
	videoResultCacheMaxSize = 64 << 20
	videoResultCacheDirName = "video-history"
)

type videoResultCacheStore struct {
	baseDir string
	mu      sync.Mutex
}

type videoResultCacheEntry struct {
	RequestID string    `json:"request_id"`
	Filename  string    `json:"filename"`
	MimeType  string    `json:"mime_type"`
	SizeBytes int64     `json:"size_bytes"`
	CreatedAt time.Time `json:"created_at"`
}

var defaultVideoResultCache = &videoResultCacheStore{
	baseDir: filepath.Join(".", "data", videoResultCacheDirName),
}

func videoResultCacheUserID(ctx context.Context, c *gin.Context) int64 {
	if c != nil && c.Request != nil {
		if userID, ok := c.Request.Context().Value(ctxkey.UserID).(int64); ok && userID > 0 {
			return userID
		}
	}
	if ctx != nil {
		if userID, ok := ctx.Value(ctxkey.UserID).(int64); ok && userID > 0 {
			return userID
		}
	}
	return 0
}

func (s *videoResultCacheStore) userDir(userID int64) string {
	return filepath.Join(s.baseDir, strconv.FormatInt(userID, 10))
}

func (s *videoResultCacheStore) indexPath(userID int64) string {
	return filepath.Join(s.userDir(userID), "index.json")
}

func (s *videoResultCacheStore) open(userID int64, requestID string) (path string, entry videoResultCacheEntry, ok bool) {
	requestID = strings.TrimSpace(requestID)
	if s == nil || userID <= 0 || requestID == "" {
		return "", videoResultCacheEntry{}, false
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	entries, err := s.loadAndNormalizeLocked(userID)
	if err != nil {
		return "", videoResultCacheEntry{}, false
	}
	for _, item := range entries {
		if item.RequestID != requestID {
			continue
		}
		fullPath := filepath.Join(s.userDir(userID), item.Filename)
		info, statErr := os.Stat(fullPath)
		if statErr != nil || info.IsDir() || info.Size() <= 0 {
			continue
		}
		return fullPath, item, true
	}
	return "", videoResultCacheEntry{}, false
}

func (s *videoResultCacheStore) save(userID int64, requestID, mimeType string, data []byte) error {
	requestID = strings.TrimSpace(requestID)
	if s == nil || userID <= 0 || requestID == "" || len(data) == 0 {
		return nil
	}
	if len(data) > videoResultCacheMaxSize {
		return fmt.Errorf("video result exceeds local cache limit")
	}
	mimeType = strings.TrimSpace(mimeType)
	if mimeType == "" {
		mimeType = "video/mp4"
	}

	s.mu.Lock()
	defer s.mu.Unlock()

	entries, err := s.loadAndNormalizeLocked(userID)
	if err != nil {
		return err
	}
	dir := s.userDir(userID)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return fmt.Errorf("create video history directory: %w", err)
	}

	filename := sanitizeVideoResultFilename(requestID) + ".mp4"
	fullPath := filepath.Join(dir, filename)
	if err := writeVideoResultFile(fullPath, data); err != nil {
		return err
	}

	entry := videoResultCacheEntry{
		RequestID: requestID,
		Filename:  filename,
		MimeType:  mimeType,
		SizeBytes: int64(len(data)),
		CreatedAt: time.Now().UTC(),
	}
	next := make([]videoResultCacheEntry, 0, len(entries)+1)
	next = append(next, entry)
	for _, item := range entries {
		if item.RequestID == requestID {
			continue
		}
		next = append(next, item)
	}
	if len(next) > videoResultCacheLimit {
		for _, expired := range next[videoResultCacheLimit:] {
			_ = os.Remove(filepath.Join(dir, expired.Filename))
		}
		next = next[:videoResultCacheLimit]
	}
	return s.writeIndexLocked(userID, next)
}

func (s *videoResultCacheStore) loadAndNormalizeLocked(userID int64) ([]videoResultCacheEntry, error) {
	data, err := os.ReadFile(s.indexPath(userID))
	if os.IsNotExist(err) {
		return []videoResultCacheEntry{}, nil
	}
	if err != nil {
		return nil, fmt.Errorf("read video history: %w", err)
	}
	var entries []videoResultCacheEntry
	if err := json.Unmarshal(data, &entries); err != nil {
		return nil, fmt.Errorf("read video history index: %w", err)
	}
	sort.SliceStable(entries, func(i, j int) bool {
		return entries[i].CreatedAt.After(entries[j].CreatedAt)
	})
	valid := make([]videoResultCacheEntry, 0, len(entries))
	seen := make(map[string]struct{}, len(entries))
	dir := s.userDir(userID)
	for _, entry := range entries {
		entry.RequestID = strings.TrimSpace(entry.RequestID)
		entry.Filename = filepath.Base(strings.TrimSpace(entry.Filename))
		if entry.RequestID == "" || entry.Filename == "" || entry.Filename == "." {
			continue
		}
		if _, exists := seen[entry.RequestID]; exists {
			continue
		}
		fullPath := filepath.Join(dir, entry.Filename)
		info, statErr := os.Stat(fullPath)
		if statErr != nil || info.IsDir() || info.Size() <= 0 {
			continue
		}
		if entry.SizeBytes <= 0 {
			entry.SizeBytes = info.Size()
		}
		if strings.TrimSpace(entry.MimeType) == "" {
			entry.MimeType = "video/mp4"
		}
		seen[entry.RequestID] = struct{}{}
		valid = append(valid, entry)
	}
	return valid, nil
}

func (s *videoResultCacheStore) writeIndexLocked(userID int64, entries []videoResultCacheEntry) error {
	dir := s.userDir(userID)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return fmt.Errorf("create video history directory: %w", err)
	}
	data, err := json.Marshal(entries)
	if err != nil {
		return err
	}
	temp, err := os.CreateTemp(dir, ".index-*.tmp")
	if err != nil {
		return err
	}
	tempName := temp.Name()
	defer os.Remove(tempName)
	if _, err := temp.Write(data); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	return os.Rename(tempName, s.indexPath(userID))
}

func sanitizeVideoResultFilename(requestID string) string {
	cleaned := strings.Map(func(r rune) rune {
		switch {
		case r >= 'a' && r <= 'z':
			return r
		case r >= 'A' && r <= 'Z':
			return r
		case r >= '0' && r <= '9':
			return r
		case r == '-' || r == '_':
			return r
		default:
			return '-'
		}
	}, strings.TrimSpace(requestID))
	cleaned = strings.Trim(cleaned, "-_")
	if cleaned == "" {
		return "video"
	}
	if len(cleaned) > 80 {
		cleaned = cleaned[:80]
	}
	return cleaned
}

func writeVideoResultFile(path string, data []byte) error {
	temp, err := os.CreateTemp(filepath.Dir(path), ".video-*.tmp")
	if err != nil {
		return fmt.Errorf("create video history file: %w", err)
	}
	tempName := temp.Name()
	defer os.Remove(tempName)
	if _, err := temp.Write(data); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	return os.Rename(tempName, path)
}

func serveCachedGrokMediaVideoContent(c *gin.Context, userID int64, requestID string, startTime time.Time) (*OpenAIForwardResult, error) {
	path, entry, ok := defaultVideoResultCache.open(userID, requestID)
	if !ok {
		return nil, nil
	}
	data, err := os.ReadFile(path)
	if err != nil || len(data) == 0 {
		return nil, nil
	}
	if c == nil {
		return nil, fmt.Errorf("gin context is required")
	}
	mimeType := strings.TrimSpace(entry.MimeType)
	if mimeType == "" {
		mimeType = "video/mp4"
	}
	c.Header("Content-Type", mimeType)
	c.Header("Content-Length", strconv.Itoa(len(data)))
	c.Header("Accept-Ranges", "bytes")
	c.Status(http.StatusOK)
	MarkResponseCommitted(c)
	if _, err := c.Writer.Write(data); err != nil {
		return nil, err
	}
	return &OpenAIForwardResult{
		RequestID: strings.TrimSpace(requestID),
		Duration:  time.Since(startTime),
	}, nil
}
