package api

import (
	"io"
	"net/http"
	"strings"
	"testing"
)

func TestPages(t *testing.T) {
	srv, _ := serve(t, Config{Contact: "help@example.com"})
	for path, want := range map[string]string{"/": "Tavuklarla", "/destek": "mailto:help@example.com", "/gizlilik": "AdMob", "/sartlar": "Sohbet", "/hesap-silme": "help@example.com?subject"} {
		res, err := http.Get(srv.URL + path)
		if err != nil {
			t.Fatal(err)
		}
		body, _ := io.ReadAll(res.Body)
		res.Body.Close()
		if res.StatusCode != 200 || !strings.Contains(string(body), want) || !strings.HasSuffix(strings.TrimSpace(string(body)), "</html>") {
			t.Errorf("%s = %d %s", path, res.StatusCode, body)
		}
	}
	if res, err := http.Get(srv.URL + "/yok"); err != nil || res.StatusCode != 404 {
		t.Errorf("unknown page: %v %v", res, err)
	}
	srv, _ = serve(t, Config{})
	if res, err := http.Get(srv.URL + "/gizlilik"); err != nil || res.StatusCode != 404 {
		t.Errorf("without an address: %v %v", res, err)
	}
}
