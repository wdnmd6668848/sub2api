package handler

import (
	"os"
	"path/filepath"
	"testing"
)

const testImageDataURL = "data:image/png;base64,aGVsbG8="

func TestImageHistoryKeepsOnlyLatestTenGenerations(t *testing.T) {
	store := newImageHistoryStore()
	store.baseDir = t.TempDir()

	var oldest imageHistoryEntry
	for i := 0; i < imageHistoryLimit+1; i++ {
		entries, err := store.add(42, "test", []imageHistoryUploadImage{
			{DataURL: testImageDataURL},
			{DataURL: testImageDataURL},
		})
		if err != nil {
			t.Fatalf("add generation %d: %v", i, err)
		}
		if i == 0 {
			oldest = entries[0]
		}
	}

	entries, err := store.list(42)
	if err != nil {
		t.Fatalf("list history: %v", err)
	}
	if len(entries) != imageHistoryLimit {
		t.Fatalf("history length = %d, want %d", len(entries), imageHistoryLimit)
	}
	for _, entry := range entries {
		if entry.ID == oldest.ID {
			t.Fatalf("oldest generation %q was not removed", oldest.ID)
		}
	}
	for _, image := range oldest.Images {
		if _, err := os.Stat(filepath.Join(store.userDir(42), image.Filename)); !os.IsNotExist(err) {
			t.Fatalf("expired image file %q still exists, stat err = %v", image.Filename, err)
		}
	}
}

func TestImageHistoryIsolatedByUser(t *testing.T) {
	store := newImageHistoryStore()
	store.baseDir = t.TempDir()

	first, err := store.add(100, "user one", []imageHistoryUploadImage{{DataURL: testImageDataURL}})
	if err != nil {
		t.Fatalf("add user one generation: %v", err)
	}
	if _, err := store.add(200, "user two", []imageHistoryUploadImage{{DataURL: testImageDataURL}}); err != nil {
		t.Fatalf("add user two generation: %v", err)
	}
	if _, _, err := store.open(200, first[0].ID, first[0].Images[0].ID); !os.IsNotExist(err) {
		t.Fatalf("user two can access user one image, err = %v", err)
	}
}
