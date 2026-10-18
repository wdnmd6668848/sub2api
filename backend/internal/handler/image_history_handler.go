package handler

import (
	"bytes"
	"crypto/rand"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/Wei-Shaw/sub2api/internal/pkg/response"
	middleware2 "github.com/Wei-Shaw/sub2api/internal/server/middleware"
	"github.com/gin-gonic/gin"
)

const (
	imageHistoryLimit        = 10
	imageHistoryMaxImageSize = 8 << 20
	imageHistoryDirectory    = "image-history"
)

type imageHistoryStore struct {
	baseDir string
	mu      sync.Mutex
}

type imageHistoryEntry struct {
	ID        string             `json:"id"`
	Prompt    string             `json:"prompt,omitempty"`
	CreatedAt time.Time          `json:"created_at"`
	Images    []imageHistoryFile `json:"images"`
}

type imageHistoryFile struct {
	ID        string `json:"id"`
	Filename  string `json:"filename"`
	MimeType  string `json:"mime_type"`
	SizeBytes int64  `json:"size_bytes"`
}

type imageHistoryUploadRequest struct {
	Prompt string                    `json:"prompt"`
	Images []imageHistoryUploadImage `json:"images"`
}

type imageHistoryUploadImage struct {
	DataURL string `json:"data_url"`
}

type decodedImageHistoryUpload struct {
	data      []byte
	mimeType  string
	extension string
}

func newImageHistoryStore() *imageHistoryStore {
	return &imageHistoryStore{baseDir: filepath.Join(".", "data", imageHistoryDirectory)}
}

func (s *imageHistoryStore) userDir(userID int64) string {
	return filepath.Join(s.baseDir, strconv.FormatInt(userID, 10))
}

func (s *imageHistoryStore) indexPath(userID int64) string {
	return filepath.Join(s.userDir(userID), "index.json")
}

func (s *imageHistoryStore) list(userID int64) ([]imageHistoryEntry, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.loadAndNormalizeLocked(userID)
}

func (s *imageHistoryStore) add(userID int64, prompt string, uploads []imageHistoryUploadImage) ([]imageHistoryEntry, error) {
	if len(uploads) == 0 || len(uploads) > 4 {
		return nil, errors.New("between one and four images are required")
	}

	decoded := make([]decodedImageHistoryUpload, 0, len(uploads))
	for _, upload := range uploads {
		data, mimeType, extension, err := decodeImageHistoryDataURL(upload.DataURL)
		if err != nil {
			return nil, err
		}
		decoded = append(decoded, decodedImageHistoryUpload{data: data, mimeType: mimeType, extension: extension})
	}

	s.mu.Lock()
	defer s.mu.Unlock()

	entries, err := s.loadAndNormalizeLocked(userID)
	if err != nil {
		return nil, err
	}
	dir := s.userDir(userID)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return nil, fmt.Errorf("create image history directory: %w", err)
	}

	entryID, err := newImageHistoryID()
	if err != nil {
		return nil, err
	}
	entry := imageHistoryEntry{
		ID:        entryID,
		Prompt:    strings.TrimSpace(prompt),
		CreatedAt: time.Now().UTC(),
		Images:    make([]imageHistoryFile, 0, len(decoded)),
	}
	createdFiles := make([]string, 0, len(decoded))
	for index, image := range decoded {
		imageID := strconv.Itoa(index + 1)
		filename := entryID + "-" + imageID + image.extension
		if err := writeImageHistoryFile(filepath.Join(dir, filename), image.data); err != nil {
			for _, created := range createdFiles {
				_ = os.Remove(filepath.Join(dir, created))
			}
			return nil, err
		}
		createdFiles = append(createdFiles, filename)
		entry.Images = append(entry.Images, imageHistoryFile{
			ID:        imageID,
			Filename:  filename,
			MimeType:  image.mimeType,
			SizeBytes: int64(len(image.data)),
		})
	}

	entries = append([]imageHistoryEntry{entry}, entries...)
	entries = normalizeImageHistoryEntries(entries)
	if len(entries) > imageHistoryLimit {
		for _, expired := range entries[imageHistoryLimit:] {
			s.removeEntryFilesLocked(userID, expired)
		}
		entries = entries[:imageHistoryLimit]
	}
	if err := s.writeIndexLocked(userID, entries); err != nil {
		return nil, err
	}
	return entries, nil
}

func (s *imageHistoryStore) open(userID int64, entryID, imageID string) (imageHistoryFile, *os.File, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	entries, err := s.loadAndNormalizeLocked(userID)
	if err != nil {
		return imageHistoryFile{}, nil, err
	}
	for _, entry := range entries {
		if entry.ID != entryID {
			continue
		}
		for _, image := range entry.Images {
			if image.ID != imageID {
				continue
			}
			file, err := os.Open(filepath.Join(s.userDir(userID), image.Filename))
			if errors.Is(err, os.ErrNotExist) {
				return imageHistoryFile{}, nil, os.ErrNotExist
			}
			return image, file, err
		}
	}
	return imageHistoryFile{}, nil, os.ErrNotExist
}

func (s *imageHistoryStore) loadAndNormalizeLocked(userID int64) ([]imageHistoryEntry, error) {
	data, err := os.ReadFile(s.indexPath(userID))
	if errors.Is(err, os.ErrNotExist) {
		return []imageHistoryEntry{}, nil
	}
	if err != nil {
		return nil, fmt.Errorf("read image history: %w", err)
	}
	var entries []imageHistoryEntry
	if err := json.Unmarshal(data, &entries); err != nil {
		return nil, fmt.Errorf("read image history index: %w", err)
	}

	normalized := normalizeImageHistoryEntries(entries)
	valid := make([]imageHistoryEntry, 0, len(normalized))
	for _, entry := range normalized {
		if entry.ID == "" {
			continue
		}
		entry.Images = s.validFilesLocked(userID, entry.Images)
		if len(entry.Images) > 0 {
			valid = append(valid, entry)
		}
	}
	if len(valid) > imageHistoryLimit {
		for _, expired := range valid[imageHistoryLimit:] {
			s.removeEntryFilesLocked(userID, expired)
		}
		valid = valid[:imageHistoryLimit]
	}
	s.removeOrphanFilesLocked(userID, valid)
	if err := s.writeIndexLocked(userID, valid); err != nil {
		return nil, err
	}
	return valid, nil
}

func (s *imageHistoryStore) validFilesLocked(userID int64, files []imageHistoryFile) []imageHistoryFile {
	seen := make(map[string]struct{}, len(files))
	valid := make([]imageHistoryFile, 0, len(files))
	for _, image := range files {
		if image.ID == "" || image.Filename == "" || filepath.Base(image.Filename) != image.Filename {
			continue
		}
		if _, duplicate := seen[image.ID]; duplicate {
			continue
		}
		if _, err := os.Stat(filepath.Join(s.userDir(userID), image.Filename)); err != nil {
			continue
		}
		seen[image.ID] = struct{}{}
		valid = append(valid, image)
	}
	return valid
}

func (s *imageHistoryStore) removeEntryFilesLocked(userID int64, entry imageHistoryEntry) {
	for _, image := range entry.Images {
		if image.Filename == "" || filepath.Base(image.Filename) != image.Filename {
			continue
		}
		_ = os.Remove(filepath.Join(s.userDir(userID), image.Filename))
	}
}

func (s *imageHistoryStore) removeOrphanFilesLocked(userID int64, entries []imageHistoryEntry) {
	known := make(map[string]struct{})
	for _, entry := range entries {
		for _, image := range entry.Images {
			known[image.Filename] = struct{}{}
		}
	}
	dir := s.userDir(userID)
	items, err := os.ReadDir(dir)
	if err != nil {
		return
	}
	for _, item := range items {
		if item.IsDir() || item.Name() == "index.json" || strings.HasPrefix(item.Name(), ".") {
			continue
		}
		if _, exists := known[item.Name()]; !exists {
			_ = os.Remove(filepath.Join(dir, item.Name()))
		}
	}
}

func (s *imageHistoryStore) writeIndexLocked(userID int64, entries []imageHistoryEntry) error {
	dir := s.userDir(userID)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return fmt.Errorf("create image history directory: %w", err)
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
	if err := temp.Chmod(0o600); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	return os.Rename(tempName, s.indexPath(userID))
}

func normalizeImageHistoryEntries(entries []imageHistoryEntry) []imageHistoryEntry {
	copyEntries := append([]imageHistoryEntry(nil), entries...)
	sort.SliceStable(copyEntries, func(i, j int) bool { return copyEntries[i].CreatedAt.After(copyEntries[j].CreatedAt) })
	seen := make(map[string]struct{}, len(copyEntries))
	valid := make([]imageHistoryEntry, 0, len(copyEntries))
	for _, entry := range copyEntries {
		if entry.ID == "" {
			continue
		}
		if _, exists := seen[entry.ID]; exists {
			continue
		}
		seen[entry.ID] = struct{}{}
		valid = append(valid, entry)
	}
	return valid
}

func newImageHistoryID() (string, error) {
	bytes := make([]byte, 12)
	if _, err := rand.Read(bytes); err != nil {
		return "", fmt.Errorf("generate image history id: %w", err)
	}
	return hex.EncodeToString(bytes), nil
}

func decodeImageHistoryDataURL(raw string) ([]byte, string, string, error) {
	raw = strings.TrimSpace(raw)
	if !strings.HasPrefix(strings.ToLower(raw), "data:image/") {
		return nil, "", "", errors.New("image must be a data URL")
	}
	comma := strings.IndexByte(raw, ',')
	if comma < 0 {
		return nil, "", "", errors.New("invalid image data URL")
	}
	header := strings.ToLower(raw[:comma])
	if !strings.Contains(header, ";base64") {
		return nil, "", "", errors.New("image data must be base64 encoded")
	}
	mimeType := strings.TrimPrefix(strings.Split(header, ";")[0], "data:")
	extension := ".png"
	switch mimeType {
	case "image/png":
		extension = ".png"
	case "image/jpeg":
		extension = ".jpg"
	case "image/webp":
		extension = ".webp"
	default:
		return nil, "", "", errors.New("unsupported image type")
	}
	data, err := base64.StdEncoding.DecodeString(raw[comma+1:])
	if err != nil || len(data) == 0 {
		return nil, "", "", errors.New("invalid image data")
	}
	if len(data) > imageHistoryMaxImageSize {
		return nil, "", "", errors.New("image is too large to keep in history")
	}
	return data, mimeType, extension, nil
}

func writeImageHistoryFile(path string, data []byte) error {
	temp, err := os.CreateTemp(filepath.Dir(path), ".image-*.tmp")
	if err != nil {
		return fmt.Errorf("create image history file: %w", err)
	}
	tempName := temp.Name()
	defer os.Remove(tempName)
	if _, err := io.Copy(temp, bytes.NewReader(data)); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Chmod(0o600); err != nil {
		_ = temp.Close()
		return err
	}
	if err := temp.Close(); err != nil {
		return err
	}
	return os.Rename(tempName, path)
}

func (h *UserHandler) ListImageHistory(c *gin.Context) {
	subject, ok := middleware2.GetAuthSubjectFromContext(c)
	if !ok || h.imageHistory == nil {
		response.Unauthorized(c, "User not authenticated")
		return
	}
	entries, err := h.imageHistory.list(subject.UserID)
	if err != nil {
		response.InternalError(c, "Unable to load image history")
		return
	}
	response.Success(c, gin.H{"items": entries, "limit": imageHistoryLimit})
}

func (h *UserHandler) SaveImageHistory(c *gin.Context) {
	subject, ok := middleware2.GetAuthSubjectFromContext(c)
	if !ok || h.imageHistory == nil {
		response.Unauthorized(c, "User not authenticated")
		return
	}
	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, int64(imageHistoryMaxImageSize*6))
	var request imageHistoryUploadRequest
	if err := c.ShouldBindJSON(&request); err != nil {
		response.BadRequest(c, "Invalid image history request")
		return
	}
	entries, err := h.imageHistory.add(subject.UserID, request.Prompt, request.Images)
	if err != nil {
		response.BadRequest(c, err.Error())
		return
	}
	response.Created(c, gin.H{"items": entries, "limit": imageHistoryLimit})
}

func (h *UserHandler) DownloadImageHistory(c *gin.Context) {
	subject, ok := middleware2.GetAuthSubjectFromContext(c)
	if !ok || h.imageHistory == nil {
		response.Unauthorized(c, "User not authenticated")
		return
	}
	image, file, err := h.imageHistory.open(subject.UserID, c.Param("generation_id"), c.Param("image_id"))
	if errors.Is(err, os.ErrNotExist) {
		response.NotFound(c, "Image history item not found")
		return
	}
	if err != nil {
		response.InternalError(c, "Unable to open image history item")
		return
	}
	defer file.Close()
	contentType := image.MimeType
	if contentType == "" {
		contentType = mime.TypeByExtension(filepath.Ext(image.Filename))
	}
	if contentType == "" {
		contentType = "application/octet-stream"
	}
	c.Header("Content-Disposition", fmt.Sprintf("attachment; filename=%q", "generated-"+c.Param("generation_id")+"-"+image.ID+filepath.Ext(image.Filename)))
	c.Header("X-Content-Type-Options", "nosniff")
	c.DataFromReader(http.StatusOK, image.SizeBytes, contentType, file, nil)
}
