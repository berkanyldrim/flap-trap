package api

import (
	"io"
	"net/http"
	"regexp"
	"strings"
	"testing"
)

func TestPages(t *testing.T) {
	srv, _ := serve(t, Config{Contact: "help@example.com"})
	for path, want := range map[string]string{"/": "Köşeye sıkıştır", "/destek": "mailto:help@example.com", "/gizlilik": "AdMob", "/sartlar": "Sohbet", "/hesap-silme": "help@example.com?subject"} {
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
	res, err := http.Get(srv.URL + "/")
	if err != nil {
		t.Fatal(err)
	}
	home, _ := io.ReadAll(res.Body)
	res.Body.Close()
	css, _ := pageFiles.ReadFile("site/site.css")
	js, _ := pageFiles.ReadFile("site/play.js")
	files := regexp.MustCompile(`/site/([\w.]+\.\w+)|url\(([\w.]+)\)`).FindAllStringSubmatch(string(home)+string(css)+string(js), -1)
	if len(files) < 20 {
		t.Errorf("only %d files on the front page", len(files))
	}
	for _, f := range files {
		if res, err := http.Get(srv.URL + "/site/" + f[1] + f[2]); err != nil || res.StatusCode != 200 {
			t.Errorf("%s: %v %v", f[0], res, err)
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
